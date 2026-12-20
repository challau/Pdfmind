import { Link } from "react-router-dom";
import { useEffect, useRef, type ReactNode } from "react";
import { ArrowUp, Paperclip, X, LoaderCircle } from "lucide-react";
export function Brand() {
  return (
    <Link className="brand" to="/">
      <svg viewBox="0 0 40 40" width="39" fill="currentColor" aria-hidden>
        <path d="M3 7Q3 3 7 5L18 10V36L6 31Q3 30 3 27Z" />
        <path d="M21 10L33 4Q37 3 37 7V26Q37 29 34 30L21 36Z" fill="#686de9" />
        <path
          d="M29 11Q29.8 17.8 35 18Q29.8 19 29 25Q28.5 19 23 18Q28.4 17 29 11"
          fill="white"
        />
      </svg>
      PDFMind
    </Link>
  );
}
export function Bot({ bubble = false }: { bubble?: boolean }) {
  return (
    <div className="bot">
      <img src="/mind.png" alt="Friendly PDFMind assistant" />
      {bubble && <div className="bubble">Hi, I’m Mind! 👋</div>}
    </div>
  );
}
export function Modal({
  title,
  close,
  children,
}: {
  title: string;
  close: () => void;
  children: ReactNode;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const el = ref.current!;
    el.showModal();
    return () => el.close();
  }, []);
  return (
    <dialog
      ref={ref}
      onCancel={close}
      aria-label={title}
      onClick={(e) => {
        if (e.target === ref.current) close();
      }}
    >
      <div className="modal">
        <div className="flex items-center justify-between gap-4 mb-5">
          <h2 className="truncate">{title}</h2>
          <button className="icon" aria-label="Close" onClick={close}>
            <X />
          </button>
        </div>
        {children}
      </div>
    </dialog>
  );
}
export function Composer({
  value,
  change,
  attach,
  send,
  busy,
  placeholder = "Ask a question about your PDF…",
}: {
  value: string;
  change: (q: string) => void;
  attach: () => void;
  send: () => void;
  busy?: boolean;
  placeholder?: string;
}) {
  return (
    <form
      className="composer"
      onSubmit={(e) => {
        e.preventDefault();
        if (!busy) send();
      }}
    >
      <button
        disabled={busy}
        type="button"
        className="icon"
        title="Attach PDF"
        aria-label="Attach PDF"
        onClick={attach}
      >
        <Paperclip size={21} />
      </button>
      <textarea
        rows={1}
        aria-label="Ask a question"
        maxLength={1500}
        placeholder={placeholder}
        value={value}
        onChange={(e) => change(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
            e.preventDefault();
            if (!busy) send();
          }
        }}
      />
      <button className="icon dark" disabled={busy} aria-label="Send question">
        {busy ? <LoaderCircle className="animate-spin" /> : <ArrowUp />}
      </button>
    </form>
  );
}
