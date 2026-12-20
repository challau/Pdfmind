import { lazy, Suspense, useRef, useState, useEffect } from "react";
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useNavigate } from "react-router-dom";
import Markdown from "react-markdown";
import gfm from "remark-gfm";
import {
  Plus,
  LibraryBig,
  RotateCcw,
  LogOut,
  Upload,
  FileText,
  LoaderCircle,
  PanelRight,
  ChevronDown,
} from "lucide-react";
import {
  api,
  checkFile,
  type Conversation,
  type Doc,
  type Source,
  type Thread,
  type Turn,
  type User,
} from "./api";
import { Bot, Brand, Composer, Modal } from "./shared";
import Library from "./Library";
import type { Draft } from "./main";
const Viewer = lazy(() => import("./Viewer"));

export default function Dashboard({
  user,
  draft,
  clear,
}: {
  user: User;
  draft: Draft;
  clear: () => void;
}) {
  const cache = useQueryClient(),
    navigate = useNavigate();
  const [selected, setSelected] = useState<string[]>([]);
  const [thread, setThread] = useState<string>();
  const [source, view] = useState<Source>();
  const [question, type] = useState(draft.question);
  const [error, report] = useState("");
  const [pending, working] = useState("");
  const [busy, lock] = useState(false);
  const [drawer, toggle] = useState(false);
  const [confirm, setConfirm] = useState<Doc | "reset" | "logout">();
  const picker = useRef<HTMLInputElement>(null),
    bottom = useRef<HTMLDivElement>(null);
  const docs = useQuery({
    queryKey: ["docs"],
    queryFn: () => api<Doc[]>("/documents"),
    refetchInterval: (q) =>
      q.state.data?.some((d) => d.status === "processing") ? 900 : false,
  });
  const threads = useQuery({
    queryKey: ["threads"],
    queryFn: () => api<Thread[]>("/conversations"),
  });
  const chat = useQuery({
    queryKey: ["chat", thread],
    enabled: !!thread,
    queryFn: () => api<Conversation>("/conversations/" + thread),
  });
  const files = docs.data || [],
    turns = chat.data?.turns || [];
  const chosen = files.filter((d) => selected.includes(d._id));
  const indexing = files.filter((d) => d.status === "processing");
  const problem =
    error ||
    docs.error?.message ||
    threads.error?.message ||
    chat.error?.message;
  useEffect(() => {
    bottom.current?.scrollIntoView({ block: "end" });
  }, [turns.length, pending, thread]);
  function reset(ids = selected) {
    setThread(undefined);
    setSelected(ids);
    view(undefined);
    report("");
    toggle(false);
  }
  function pick() {
    picker.current?.click();
  }
  function showLibrary() {
    toggle(window.matchMedia("(max-width: 1000px)").matches || !!source);
    document.querySelector<HTMLInputElement>(".search input")?.focus();
  }
  async function run(action: () => Promise<void>) {
    if (busy) return;
    report("");
    lock(true);
    try {
      await action();
    } catch (e) {
      report((e as Error).message);
      toggle(false);
    } finally {
      lock(false);
    }
  }
  function upload(files: File[]) {
    if (!files.length) return;
    run(async () => {
      const ids: string[] = [],
        errors: string[] = [];
      for (const file of files) {
        const issue = checkFile(file);
        if (issue) {
          errors.push(issue);
          continue;
        }
        const form = new FormData();
        form.set("file", file);
        try {
          const doc = await api<Doc>("/documents/upload", "POST", form);
          ids.push(doc._id);
        } catch (e) {
          errors.push((e as Error).message);
        }
      }
      if (ids.length) {
        reset(ids.slice(0, 10));
        await docs.refetch();
      }
      if (ids.length > 10)
        errors.push("Only the first ten files are selected.");
      report(errors.join(" "));
    });
  }
  useEffect(() => {
    upload(draft.files);
    clear();
  }, []);
  function send() {
    if (!selected.length) {
      if (!files.length) pick();
      else showLibrary();
      return;
    }
    if (!question.trim()) {
      document.querySelector("textarea")?.focus();
      return;
    }
    if (
      chosen.length !== selected.length ||
      chosen.some((d) => d.status !== "ready")
    ) {
      report("Select ready PDFs to continue.");
      showLibrary();
      return;
    }
    run(async () => {
      const q = question.trim();
      working(q);
      type("");
      try {
        const result = await api<Turn & { conversationId: string }>(
          "/chat",
          "POST",
          { question: q, documentIds: selected, conversationId: thread },
        );
        cache.setQueryData(["chat", result.conversationId], {
          turns: [...turns, result],
        });
        setThread(result.conversationId);
        await threads.refetch();
      } catch (e) {
        type(q);
        throw e;
      } finally {
        working("");
      }
    });
  }
  function accept() {
    const target = confirm;
    setConfirm(undefined);
    run(async () => {
      if (target === "logout") {
        await api("/auth/logout", "POST");
        cache.clear();
        navigate("/", { replace: true });
        return;
      }
      if (target === "reset") {
        await api("/conversations/" + thread, "DELETE");
        reset();
      } else if (target) {
        try {
          await api("/documents/" + target._id, "DELETE");
          if (selected.includes(target._id))
            reset(selected.filter((x) => x !== target._id));
          view(undefined);
        } finally {
          await docs.refetch();
        }
      }
      await threads.refetch();
    });
  }
  const ready = chosen.length > 0 && chosen.every((d) => d.status === "ready");
  const title =
    chosen.length === 1
      ? chosen[0].filename
      : chosen.length
        ? chosen.length + " PDFs selected"
        : "Select PDFs";
  return (
    <div
      className={
        "workspace " + (drawer ? "drawer " : "") + (source ? "reading" : "")
      }
    >
      <input
        hidden
        multiple
        type="file"
        accept="application/pdf"
        ref={picker}
        onChange={(e) => {
          upload(Array.from(e.target.files || []));
          e.target.value = "";
        }}
      />
      <nav className="rail">
        <button
          className="icon dark"
          title="New chat"
          disabled={busy}
          onClick={() => {
            reset();
            type("");
          }}
        >
          <Plus />
        </button>
        <button
          className="icon"
          title="Upload PDF"
          disabled={busy}
          onClick={pick}
        >
          <Upload />
        </button>
        <button
          className="icon"
          title="Toggle library"
          onClick={() => toggle(!drawer)}
        >
          <LibraryBig />
        </button>
        <button
          className="icon"
          title="Reset conversation"
          disabled={!thread || busy}
          onClick={() => setConfirm("reset")}
        >
          <RotateCcw />
        </button>
        <button
          className="icon exit"
          disabled={busy}
          title="Log out"
          onClick={() => setConfirm("logout")}
        >
          <LogOut />
        </button>
      </nav>
      <main className="panel chat">
        <header>
          <Brand />
          <button className="selector" onClick={showLibrary}>
            <span className="truncate">{title}</span>
            <ChevronDown size={16} />
          </button>
          <button
            className="icon"
            title="Documents and history"
            onClick={() => toggle(!drawer)}
          >
            <PanelRight size={20} />
          </button>
        </header>
        <section className="feed">
          {(chat.isFetching && !turns.length) || docs.isPending ? (
            <LoaderCircle className="animate-spin m-auto" />
          ) : !turns.length && !pending ? (
            <div className="empty">
              <Bot />
              <h2>Hi {user.name.split(" ")[0]},</h2>
              <h1>
                {ready
                  ? "What would you like to know?"
                  : indexing.length
                    ? "Indexing your PDFs…"
                    : files.length
                      ? "Choose a PDF to chat."
                      : "Let’s chat with a PDF."}
              </h1>
              <p>
                {ready
                  ? "Ask a question or try a prompt below."
                  : indexing.length
                    ? indexing
                        .map((d) => d.filename + " · " + d.progress + "%")
                        .join(", ")
                    : files.length
                      ? "Select up to 10 ready documents in your library."
                      : "Upload a text-based PDF up to 20 MB."}
              </p>
              {ready ? (
                <div className="prompts">
                  {[
                    "Summarize the main points",
                    "What are the key findings?",
                  ].map((s) => (
                    <button className="chip" key={s} onClick={() => type(s)}>
                      {s}
                    </button>
                  ))}
                </div>
              ) : (
                <button
                  disabled={busy}
                  className="pill dark mt-5"
                  onClick={files.length ? showLibrary : pick}
                >
                  {files.length ? (
                    <>
                      <LibraryBig size={17} />
                      View library
                    </>
                  ) : (
                    <>
                      <Upload size={17} />
                      Upload PDF
                    </>
                  )}
                </button>
              )}
            </div>
          ) : (
            <div className="stream">
              {turns.map((turn, i) => (
                <article key={i}>
                  <div className="question">{turn.question}</div>
                  <div className="answer">
                    <Markdown
                      remarkPlugins={[gfm]}
                      skipHtml
                      disallowedElements={["img", "a"]}
                      unwrapDisallowed
                    >
                      {turn.answer}
                    </Markdown>
                    <div className="flex flex-wrap gap-2">
                      {turn.citations.map((c) => (
                        <button
                          key={c.documentId + c.page}
                          className="cite"
                          title={c.quote}
                          onClick={() => view({ ...c })}
                        >
                          <FileText size={15} />
                          <span className="truncate">{c.filename}</span> · p.{" "}
                          {c.page}
                        </button>
                      ))}
                    </div>
                  </div>
                </article>
              ))}
              {pending && (
                <>
                  <div className="question">{pending}</div>
                  <div className="answer">Reading your sources…</div>
                </>
              )}
              <div ref={bottom} />
            </div>
          )}
        </section>
        <footer>
          {problem && (
            <p role="alert">
              {problem}{" "}
              <button
                onClick={() => {
                  report("");
                  docs.refetch();
                  threads.refetch();
                  if (thread) chat.refetch();
                }}
              >
                Dismiss & refresh
              </button>
            </p>
          )}
          <Composer
            value={question}
            change={type}
            send={send}
            busy={busy || chat.isFetching}
            attach={pick}
          />
        </footer>
      </main>
      {source && (
        <Suspense fallback={<p>Loading viewer…</p>}>
          <Viewer
            key={source.documentId + "-" + source.page + "-" + source.quote}
            source={source}
            close={() => view(undefined)}
          />
        </Suspense>
      )}
      <button
        className="shade"
        aria-label="Close library"
        onClick={() => toggle(false)}
      />
      <Library
        docs={files}
        threads={threads.data || []}
        active={thread}
        busy={busy}
        selected={selected}
        pick={pick}
        select={(d) => {
          if (selected.length === 10 && !selected.includes(d._id)) {
            report("Choose up to ten PDFs.");
            toggle(false);
            return;
          }
          setThread(undefined);
          report("");
          setSelected(
            selected.includes(d._id)
              ? selected.filter((x) => x !== d._id)
              : [...selected, d._id],
          );
        }}
        open={(s) => {
          view(s);
          toggle(false);
        }}
        remove={setConfirm}
        retry={(d) =>
          run(async () => {
            await api("/documents/" + d._id + "/retry", "POST");
            await docs.refetch();
          })
        }
        load={(t) => {
          reset(t.documentIds);
          setThread(t._id);
          type("");
        }}
        close={() => toggle(false)}
      />
      {confirm && (
        <Modal
          title={
            confirm === "reset"
              ? "Reset conversation?"
              : confirm === "logout"
                ? "Log out?"
                : "Delete PDF?"
          }
          close={() => setConfirm(undefined)}
        >
          <p>
            {confirm === "reset"
              ? "This permanently deletes this conversation. Your PDFs will stay in your library."
              : confirm === "logout"
                ? user.email
                : "This removes " +
                  confirm.filename +
                  ", its vectors and all chats using it."}
          </p>
          <div className="flex justify-end gap-5 mt-6">
            <button onClick={() => setConfirm(undefined)}>Cancel</button>
            <button className="pill dark" onClick={accept}>
              {confirm === "logout"
                ? "Log out"
                : confirm === "reset"
                  ? "Reset"
                  : "Delete"}
            </button>
          </div>
        </Modal>
      )}
    </div>
  );
}
