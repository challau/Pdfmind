// Flutter owns navigation and zoom. PDF.js decodes the original file on demand.
window.openReader = async (id) => {
  const pdfjs = await import('/pdfjs/pdf.min.mjs');
  pdfjs.GlobalWorkerOptions.workerSrc = '/pdfjs/pdf.worker.min.mjs';
  const pdf = await pdfjs.getDocument({
    url: '/api/documents/' + encodeURIComponent(id) + '/file',
    cMapUrl: '/pdfjs/cmaps/', cMapPacked: true, standardFontDataUrl: '/pdfjs/standard_fonts/',
    wasmUrl: '/pdfjs/wasm/', iccUrl: '/pdfjs/iccs/', isEvalSupported: false,
  }).promise;
  return {
    pages: pdf.numPages,
    close() { pdf.destroy(); },
    async render(number) {
      const page = await pdf.getPage(number);
      const bounds = page.getViewport({scale: 1});
      const scale = Math.min(1920 / bounds.width, 3072 / bounds.height);
      const viewport = page.getViewport({scale});
      const canvas = document.createElement('canvas');
      canvas.width = Math.ceil(viewport.width);
      canvas.height = Math.ceil(viewport.height);
      await page.render({canvas, viewport}).promise;
      const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/png'));
      page.cleanup();
      return new Uint8Array(await blob.arrayBuffer());
    },
  };
};
