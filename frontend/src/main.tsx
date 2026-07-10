import React from "react";
import ReactDOM from "react-dom/client";
import "./styles/ds/styles.css"; // Popay Design System (_ds): colors_and_type + V26 tokens + primitives
import "./styles/app.css";
import { App } from "./App";

ReactDOM.createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
