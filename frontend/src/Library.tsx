import { useState } from "react";
import {
  Trash2,
  MessageSquare,
  Upload,
  BookOpen,
  Search,
  RefreshCw,
} from "lucide-react";
import type { Doc, Source, Thread } from "./api";
type Props = {
  docs: Doc[];
  threads: Thread[];
  selected: string[];
  active?: string;
  busy: boolean;
  pick: () => void;
  select: (d: Doc) => void;
  open: (s: Source) => void;
  remove: (d: Doc) => void;
  retry: (d: Doc) => void;
  load: (t: Thread) => void;
  close: () => void;
};
export default function Library({
  docs,
  threads,
  selected,
  active,
  busy,
  pick,
  select,
  open,
  remove,
  retry,
  load,
  close,
}: Props) {
  const [filter, search] = useState("");
  const matches = (text: string) =>
    text.toLowerCase().includes(filter.toLowerCase());
  return (
    <aside className="library">
      <div className="flex items-center justify-between">
        <h3>My documents</h3>
        <button className="hide-desk" onClick={close}>
          Done
        </button>
      </div>
      <label className="search">
        <Search size={18} />
        <input
          aria-label="Search library"
          placeholder="Search PDFs and chats"
          value={filter}
          onChange={(e) => search(e.target.value)}
        />
      </label>
      <button
        className="pill dark justify-center w-full"
        disabled={busy}
        onClick={pick}
      >
        <Upload size={17} />
        Upload PDF
      </button>
      <div className="doclist">
        {docs
          .filter((d) => matches(d.filename))
          .map((d) => (
            <div
              key={d._id}
              className={"doc " + (selected.includes(d._id) ? "checked" : "")}
            >
              <div className="flex items-center gap-2">
                <input
                  type="checkbox"
                  aria-label={"Select " + d.filename}
                  checked={selected.includes(d._id)}
                  disabled={busy || d.status !== "ready"}
                  onChange={() => select(d)}
                />
                <button
                  className="truncate flex-1 text-left"
                  title={"View " + d.filename}
                  disabled={d.status === "deleting"}
                  onClick={() =>
                    open({
                      documentId: d._id,
                      filename: d.filename,
                      page: 1,
                      quote: "",
                    })
                  }
                >
                  {d.filename}
                </button>
                <button
                  title="Delete PDF"
                  disabled={busy || d.status === "processing"}
                  onClick={() => remove(d)}
                >
                  <Trash2 size={15} />
                </button>
              </div>
              {d.status === "ready" ? (
                <small>
                  {d.pages} pages · {Math.max(1, Math.round(d.size / 1024))} KB
                </small>
              ) : d.status === "processing" ? (
                <>
                  <small>Indexing {d.progress}%</small>
                  <progress value={d.progress} max={100} />
                </>
              ) : d.status === "failed" ? (
                <p role="alert">
                  {d.error}{" "}
                  <button disabled={busy} onClick={() => retry(d)}>
                    <RefreshCw size={13} /> Retry
                  </button>
                </p>
              ) : (
                <small>Deletion pending · retry with trash</small>
              )}
            </div>
          ))}
        {!docs.some((d) => matches(d.filename)) && (
          <p className="hint">
            {docs.length
              ? "No matching PDFs"
              : "Your uploaded PDFs will appear here."}
          </p>
        )}
      </div>
      <h3 className="flex items-center gap-2">
        <BookOpen size={18} /> Chat history
      </h3>
      <div className="history">
        {threads
          .filter((t) => matches(t.title))
          .map((t) => (
            <button
              className={active === t._id ? "checked" : ""}
              key={t._id}
              disabled={busy}
              onClick={() => load(t)}
            >
              <MessageSquare size={16} className="shrink-0" />
              <span className="truncate">{t.title}</span>
            </button>
          ))}
        {!threads.some((t) => matches(t.title)) && (
          <p className="hint">
            {threads.length
              ? "No matching chats"
              : "Start a conversation to save it here."}
          </p>
        )}
      </div>
      <div className="helper">
        <BotTip />
      </div>
    </aside>
  );
}
function BotTip() {
  return (
    <>
      <span>Click a citation to open its page.</span>
      <img src="/mind.png" alt="" />
    </>
  );
}
