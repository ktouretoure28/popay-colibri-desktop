// Render deploy shim.
// The Render service runs `node server.js` from the repo ROOT, but the BFF
// lives in backend/. This shim delegates to it so startup works whether the
// service's Root Directory is the repo root OR backend/.
// (backend/server.js resolves its own paths via __dirname, so cwd is irrelevant.)
require("./backend/server.js");
