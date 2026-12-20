import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwind from "@tailwindcss/vite";
const proxy = { "/api": "http://127.0.0.1:4000" };
export default defineConfig({
  plugins: [react(), tailwind()],
  server: { proxy, port: 5173, strictPort: true },
  preview: { proxy },
});
