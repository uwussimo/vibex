import Foundation

/// JavaScript injected into every browser tab.
enum BrowserScripts {
    /// Captures console output, uncaught errors, fetch and XHR activity and posts them to the host.
    static let capture = #"""
    (() => {
      if (window.__vibexCapture) { return; }
      window.__vibexCapture = true;
      const post = (name, body) => {
        try { window.webkit.messageHandlers[name].postMessage(body); } catch (e) {}
      };
      // Bounded: a page logging a big state tree mustn't stall on serializing all of it.
      const brief = (value) => {
        const seen = new WeakSet();
        let budget = 2000;
        const walk = (v, depth) => {
          if (budget <= 0) { return '…'; }
          if (v === null || typeof v !== 'object') {
            const text = typeof v === 'string' ? v.slice(0, 500) : v;
            budget -= String(text).length;
            return text;
          }
          if (seen.has(v)) { return '[Circular]'; }
          if (depth >= 4) { return Array.isArray(v) ? `[Array(${v.length})]` : '{…}'; }
          seen.add(v);
          if (Array.isArray(v)) {
            const items = v.slice(0, 50).map((x) => walk(x, depth + 1));
            if (v.length > 50) { items.push(`… ${v.length - 50} more`); }
            return items;
          }
          const out = {};
          let count = 0;
          for (const key in v) {
            if (count++ >= 50 || budget <= 0) { out['…'] = 'more'; break; }
            budget -= key.length;
            try { out[key] = walk(v[key], depth + 1); } catch (e) { out[key] = '?'; }
          }
          return out;
        };
        try { return JSON.stringify(walk(value, 0)); } catch (e) { return String(value); }
      };
      const format = (args) => args.map((a) => {
        if (a instanceof Error) { return a.stack || a.message; }
        if (typeof a === 'object' && a !== null) { return brief(a); }
        return String(a);
      }).join(' ');
      for (const level of ['log', 'info', 'warn', 'error', 'debug']) {
        const original = console[level];
        console[level] = (...args) => {
          post('vibexConsole', { level, text: format(args).slice(0, 2000), ts: Date.now() });
          try { original.apply(console, args); } catch (e) {}
        };
      }
      // Media events don't bubble, so these listen on the way down. Both are for BrowserTab's sleep.
      let mediaReported = 0;
      const reportMedia = (event) => {
        const media = event.target;
        if (!(media instanceof HTMLMediaElement) || media.paused || Date.now() - mediaReported < 20000) { return; }
        mediaReported = Date.now();
        post('vibexMedia', {});
      };
      document.addEventListener('playing', reportMedia, true);
      document.addEventListener('timeupdate', reportMedia, true);
      let inputReported = false;
      document.addEventListener('input', () => {
        if (inputReported) { return; }
        inputReported = true;
        post('vibexInput', {});
      }, true);
      window.addEventListener('error', (event) => {
        post('vibexConsole', { level: 'error', text: `${event.message} (${event.filename}:${event.lineno})`, ts: Date.now() });
      });
      window.addEventListener('unhandledrejection', (event) => {
        const reason = event.reason && (event.reason.stack || event.reason.message || String(event.reason));
        post('vibexConsole', { level: 'error', text: `Unhandled rejection: ${reason}`, ts: Date.now() });
      });
      const originalFetch = window.fetch;
      if (originalFetch) {
        window.fetch = async (input, init) => {
          const started = performance.now();
          const url = typeof input === 'string' ? input : (input && input.url) || String(input);
          const method = (init && init.method) || (input && input.method) || 'GET';
          try {
            const response = await originalFetch(input, init);
            post('vibexNetwork', { method, url, status: response.status, ms: Math.round(performance.now() - started), type: 'fetch', ts: Date.now() });
            return response;
          } catch (error) {
            post('vibexNetwork', { method, url, status: 0, error: String(error), ms: Math.round(performance.now() - started), type: 'fetch', ts: Date.now() });
            throw error;
          }
        };
      }
      const open = XMLHttpRequest.prototype.open;
      const send = XMLHttpRequest.prototype.send;
      XMLHttpRequest.prototype.open = function (method, url) {
        this.__vibex = { method, url: String(url) };
        return open.apply(this, arguments);
      };
      XMLHttpRequest.prototype.send = function () {
        const started = performance.now();
        this.addEventListener('loadend', () => {
          const info = this.__vibex || {};
          post('vibexNetwork', { method: info.method || 'GET', url: info.url || '', status: this.status, ms: Math.round(performance.now() - started), type: 'xhr', ts: Date.now() });
        });
        return send.apply(this, arguments);
      };
    })();
    """#
}
