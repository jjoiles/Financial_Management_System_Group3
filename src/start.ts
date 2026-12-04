import {
  createCsrfMiddleware,
  createMiddleware,
  createStart,
} from "@tanstack/react-start";
import { setResponseHeader } from "@tanstack/react-start/server";

const csrfMiddleware = createCsrfMiddleware({
  filter: (ctx) => ctx.handlerType === "serverFn",
});

const securityHeadersMiddleware = createMiddleware().server(
  async ({ next, request }) => {
    setResponseHeader("X-Content-Type-Options", "nosniff");
    setResponseHeader("X-Frame-Options", "DENY");
    setResponseHeader(
      "Referrer-Policy",
      "strict-origin-when-cross-origin",
    );
    setResponseHeader(
      "Permissions-Policy",
      "camera=(), microphone=(), geolocation=()",
    );

    if (new URL(request.url).protocol === "https:") {
      setResponseHeader(
        "Strict-Transport-Security",
        "max-age=31536000",
      );
    }

    return next();
  },
);

export const startInstance = createStart(() => ({
  requestMiddleware: [
    csrfMiddleware,
    securityHeadersMiddleware,
  ],
}));
