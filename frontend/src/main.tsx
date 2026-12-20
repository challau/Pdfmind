import "@fontsource-variable/dm-sans";
import "./style.css";
import { createRoot } from "react-dom/client";
import {
  BrowserRouter,
  Routes,
  Route,
  Link,
  Navigate,
  useNavigate,
} from "react-router-dom";
import {
  QueryClient,
  QueryClientProvider,
  useQuery,
  useQueryClient,
} from "@tanstack/react-query";
import { useRef, useState } from "react";
import {
  ArrowUpRight,
  ArrowRight,
  Eye,
  EyeOff,
  Bookmark,
  MessageCircleMore,
  FileText,
  ListChecks,
  ScanSearch,
  Sparkles,
  X,
} from "lucide-react";
import { api, ApiError, checkFile, type User } from "./api";
import { Brand, Bot, Composer, Modal } from "./shared";
import Dashboard from "./Dashboard";

const client = new QueryClient({
  defaultOptions: { queries: { retry: false, refetchOnWindowFocus: false } },
});
const cards = [
  {
    title: "Upload a PDF",
    text: "Add one or more documents to your library.",
    detail:
      "Choose text-based PDFs up to 20 MB and 500 pages each. Scans need OCR first. PDFMind indexes each page so you can search across selected files.",
    icon: FileText,
  },
  {
    title: "Ask anything",
    text: "Get clear answers in a natural conversation.",
    detail:
      "Select up to ten ready PDFs. Ask a specific question, then follow up in the same chat. Switching files starts a fresh conversation.",
    icon: MessageCircleMore,
  },
  {
    title: "See the sources",
    text: "Jump straight to the page behind each answer.",
    detail:
      "Click a source below an answer to open the cited page and read the supporting quote. Double-check important details in the original PDF.",
    icon: Bookmark,
  },
];
const prompts = [
  {
    icon: Sparkles,
    label: "Summarize",
    q: "Summarize the main points of this document.",
  },
  {
    icon: ListChecks,
    label: "Key takeaways",
    q: "What are the key takeaways from this PDF?",
  },
  {
    icon: ScanSearch,
    label: "Explain a concept",
    q: "Explain the main concept in simple terms.",
  },
];
export type Draft = { question: string; files: File[] };
function Landing({
  user,
  draft,
  setDraft,
}: {
  user?: User | null;
  draft: Draft;
  setDraft: (d: Draft) => void;
}) {
  const navigate = useNavigate();
  const [info, show] = useState<number | null>(null);
  const [error, setError] = useState("");
  const picker = useRef<HTMLInputElement>(null);
  const begin = () => navigate(user ? "/app" : "/signup");
  return (
    <main className="public panel">
      <header>
        <Brand />
        <nav>
          {user ? (
            <Link to="/app" className="pill dark">
              Open workspace <ArrowUpRight size={18} />
            </Link>
          ) : (
            <>
              <Link to="/login">Log in</Link>
              <Link className="pill dark" to="/signup">
                Create account <ArrowUpRight size={18} />
              </Link>
            </>
          )}
        </nav>
      </header>
      <section className="landing">
        <div className="hero">
          <h1>
            Your PDFs,
            <br />
            <span>ready to chat.</span>
          </h1>
          <Bot bubble />
        </div>
        <div className="features">
          {cards.map(({ title, text, icon: Icon }, i) => (
            <button
              key={title}
              onClick={() => (i === 0 ? picker.current?.click() : show(i))}
              className={"feature f" + i}
            >
              <span className="art">
                <Icon size={31} strokeWidth={1.85} />
              </span>
              <ArrowUpRight className="corner" size={20} />
              <strong>{title}</strong>
              <span>{text}</span>
            </button>
          ))}
        </div>
        <div className="start">
          {draft.files.length > 0 && (
            <button
              className="chip mb-3"
              onClick={() => setDraft({ ...draft, files: [] })}
            >
              {draft.files.length} PDF(s) selected <X size={16} />
            </button>
          )}
          {error && <p role="alert">{error}</p>}
          <Composer
            value={draft.question}
            change={(question) => setDraft({ ...draft, question })}
            send={begin}
            attach={() => picker.current?.click()}
            placeholder="Ask anything about your PDF…"
          />
          <div className="prompts">
            {prompts.map(({ q, label, icon: Icon }) => (
              <button
                className="chip"
                key={q}
                onClick={() => {
                  setDraft({ ...draft, question: q });
                  document.querySelector("textarea")?.focus();
                }}
              >
                <Icon size={16} />
                {label}
              </button>
            ))}
          </div>
        </div>
      </section>
      <input
        hidden
        multiple
        type="file"
        accept="application/pdf"
        ref={picker}
        onChange={(e) => {
          const files = Array.from(e.target.files || []);
          e.target.value = "";
          if (!files.length) return;
          const msg = files.map(checkFile).find(Boolean);
          setError(msg || "");
          if (!msg) {
            setDraft({ ...draft, files });
            begin();
          }
        }}
      />
      {info !== null && (
        <Modal title={cards[info].title} close={() => show(null)}>
          <p>{cards[info].detail}</p>
          <button className="dark pill mt-6" onClick={begin}>
            Get started <ArrowRight size={18} />
          </button>
        </Modal>
      )}
    </main>
  );
}
function Account({ signup, files }: { signup: boolean; files: File[] }) {
  const [error, setError] = useState("");
  const [visible, toggle] = useState(false);
  const [busy, setBusy] = useState(false);
  const cache = useQueryClient(),
    navigate = useNavigate();
  const title = signup ? "Create account" : "Log in";
  return (
    <main className="panel account">
      <header>
        <Brand />
        <Link to="/">Back home</Link>
      </header>
      <section>
        <div className="greeting">
          <Bot />
          <h1>{signup ? "Meet your PDF assistant." : "Welcome back."}</h1>
        </div>
        <form
          className="auth"
          onSubmit={async (e) => {
            e.preventDefault();
            setBusy(true);
            setError("");
            try {
              const data = Object.fromEntries(new FormData(e.currentTarget));
              const user = await api<User>(
                "/auth/" + (signup ? "signup" : "login"),
                "POST",
                data,
              );
              cache.setQueryData(["me"], user);
              navigate("/app", { replace: true });
            } catch (e) {
              setError((e as Error).message);
            } finally {
              setBusy(false);
            }
          }}
        >
          <h2>{title}</h2>
          {files.length > 0 && (
            <p className="text-sm">
              {files.length} PDF(s) will upload after you sign in.
            </p>
          )}
          {signup && (
            <label>
              Full name
              <input
                name="name"
                autoComplete="name"
                required
                maxLength={60}
                placeholder="Your name"
              />
            </label>
          )}
          <label>
            Email
            <input
              name="email"
              type="email"
              autoComplete="email"
              required
              maxLength={254}
              placeholder="you@example.com"
            />
          </label>
          <label>
            Password
            <div className="relative">
              <input
                type={visible ? "text" : "password"}
                name="password"
                autoComplete={signup ? "new-password" : "current-password"}
                required
                minLength={8}
                maxLength={128}
                placeholder="At least 8 characters"
              />
              <button
                className="eye"
                type="button"
                onClick={() => toggle(!visible)}
                aria-label={visible ? "Hide password" : "Show password"}
              >
                {visible ? <EyeOff size={18} /> : <Eye size={18} />}
              </button>
            </div>
          </label>
          {error && <p role="alert">{error}</p>}
          <button className="dark pill justify-center" disabled={busy}>
            {busy ? "Please wait…" : title}
            <ArrowRight size={18} />
          </button>
          <p className="text-sm text-center">
            {signup ? "Already have an account?" : "New to PDFMind?"}{" "}
            <Link to={signup ? "/login" : "/signup"}>
              {signup ? "Log in" : "Sign up"}
            </Link>
          </p>
        </form>
      </section>
    </main>
  );
}
function App() {
  const [draft, setDraft] = useState<Draft>({ question: "", files: [] });
  const {
    data: user,
    isPending,
    error,
    refetch,
  } = useQuery({
    queryKey: ["me"],
    queryFn: async () => {
      try {
        return await api<User>("/auth/me");
      } catch (e) {
        if (e instanceof ApiError && e.status === 401) return null;
        throw e;
      }
    },
    staleTime: Infinity,
  });
  return (
    <Routes>
      <Route
        path="/"
        element={<Landing user={user} draft={draft} setDraft={setDraft} />}
      />
      {["login", "signup"].map((path) => (
        <Route
          key={path}
          path={"/" + path}
          element={
            user ? (
              <Navigate to="/app" replace />
            ) : (
              <Account
                key={path}
                signup={path === "signup"}
                files={draft.files}
              />
            )
          }
        />
      ))}
      <Route
        path="/app"
        element={
          isPending ? (
            <p>Loading workspace…</p>
          ) : error ? (
            <button onClick={() => refetch()}>{error.message} Retry</button>
          ) : user ? (
            <Dashboard
              user={user}
              draft={draft}
              clear={() => setDraft({ question: "", files: [] })}
            />
          ) : (
            <Navigate to="/login" replace />
          )
        }
      />
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
createRoot(document.getElementById("root")!).render(
  <BrowserRouter>
    <QueryClientProvider client={client}>
      <App />
    </QueryClientProvider>
  </BrowserRouter>,
);
