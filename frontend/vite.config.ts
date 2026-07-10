import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

// Colibri Desktop frontend.
// - Dev: proxy /api -> BFF (localhost:8080) so the browser is same-origin and
//   the JWT never leaves the backend.
// - Build: emit the compiled SPA into ../public so the zero-dependency BFF
//   serves it as-is (Render deploy unchanged). Relative base for portability.
export default defineConfig({
  plugins: [react()],
  base: "./",
  server: {
    port: 5173,
    proxy: {
      "/api": {
        target: "http://localhost:8080",
        changeOrigin: true,
      },
    },
  },
  build: {
    outDir: "../public",
    emptyOutDir: true,
  },
});
