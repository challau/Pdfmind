import { useState, useEffect, useRef } from "react";
import { Document, Page, pdfjs } from "react-pdf";
import { ChevronLeft, ChevronRight, Minus, Plus, X } from "lucide-react";
import type { Source } from "./api";
import "react-pdf/dist/Page/TextLayer.css";
pdfjs.GlobalWorkerOptions.workerSrc = new URL(
  "pdfjs-dist/build/pdf.worker.min.mjs",
  import.meta.url,
).toString();

export default function Viewer({
  source,
  close,
}: {
  source: Source;
  close: () => void;
}) {
  const [page, go] = useState(source.page),
    [zoom, scale] = useState(1),
    [pages, total] = useState(0),
    [width, resize] = useState(400);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const observer = new ResizeObserver(([e]) => resize(e.contentRect.width));
    observer.observe(ref.current!);
    return () => observer.disconnect();
  }, []);
  useEffect(() => {
    ref.current?.scrollTo(0, 0);
  }, [page, source]);
  return (
    <section className="viewer">
      <div className="flex items-center justify-between p-3 gap-3">
        <strong className="truncate">{source.filename}</strong>
        <button className="icon" onClick={close} aria-label="Close PDF">
          <X />
        </button>
      </div>
      <div className="tools">
        <button
          aria-label="Previous page"
          disabled={page === 1}
          onClick={() => go(page - 1)}
        >
          <ChevronLeft />
        </button>
        <input
          aria-label="Page"
          key={page}
          type="number"
          min={1}
          max={pages}
          defaultValue={page}
          onBlur={(e) => {
            const n = Number(e.target.value);
            if (Number.isInteger(n) && n > 0 && n <= pages) go(n);
            else e.target.value = String(page);
          }}
          onKeyDown={(e) => {
            if (e.key === "Enter") e.currentTarget.blur();
          }}
        />{" "}
        / {pages || "…"}
        <button
          aria-label="Next page"
          disabled={page >= pages}
          onClick={() => go(page + 1)}
        >
          <ChevronRight />
        </button>
        <button
          aria-label="Zoom out"
          disabled={zoom <= 0.5}
          onClick={() => scale(zoom - 0.25)}
        >
          <Minus />
        </button>
        {Math.round(zoom * 100)}%
        <button
          aria-label="Zoom in"
          disabled={zoom >= 3}
          onClick={() => scale(zoom + 0.25)}
        >
          <Plus />
        </button>
      </div>
      {source.quote && (
        <button className="quote" onClick={() => go(source.page)}>
          Page {source.page} · “{source.quote}”
        </button>
      )}
      <div ref={ref} className="overflow-auto flex-1 bg-slate-200 p-2">
        <Document
          file={"/api/documents/" + source.documentId + "/file"}
          onLoadSuccess={(doc) => total(doc.numPages)}
          error="Unable to open PDF. Close and try again."
        >
          <Page
            pageNumber={page}
            width={Math.max(width, 180)}
            scale={zoom}
            renderAnnotationLayer={false}
          />
        </Document>
      </div>
    </section>
  );
}
