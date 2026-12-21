// Preloaded into mcp-remote by mcp-from-claude when MCP_FETCH_ORIGIN is set.
// Some OAuth servers reject any request without an Origin header (a browser CSRF guard),
// and Node's fetch sends none. This adds the header to the requests to that origin.
const origin = process.env.MCP_FETCH_ORIGIN;
if (origin) {
  const host = new URL(origin).host;
  const real = globalThis.fetch;
  globalThis.fetch = (input, init = {}) => {
    const url = new URL(typeof input === "string" || input instanceof URL ? input : input.url);
    if (url.host !== host) return real(input, init);
    const headers = new Headers(init.headers || (input instanceof Request ? input.headers : undefined));
    if (!headers.has("origin")) headers.set("origin", origin);
    return real(input, { ...init, headers });
  };
}
