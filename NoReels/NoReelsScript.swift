// Το ίδιο script με το no-reels.user.js, αλλά μέσα στο app.
enum NoReelsScript {
    static let source = #"""
(function () {
  "use strict";
  if (window.__noReels) return;
  window.__noReels = true;

  const CSS = `
    a[href="/reels/"],
    a[href$="/reels/"],
    a:has(svg[aria-label="Reels"]),
    a:has(svg[aria-label="Reel"]) { display: none !important; }

    article:has(a[href*="/reel/"]),
    article:has(a[href*="/reels/"]) { display: none !important; }

    html.noreels-explore main a[href*="/p/"],
    html.noreels-explore main a[href*="/reel/"],
    html.noreels-explore main video { display: none !important; }

    a[href*="/reel/"] { display: none !important; }
  `;

  function injectCSS() {
    if (document.getElementById("noreels-style")) return;
    const style = document.createElement("style");
    style.id = "noreels-style";
    style.textContent = CSS;
    (document.head || document.documentElement).appendChild(style);
  }

  function isReelsPath(path) {
    return /^\/reels?(\/|$)/.test(path) || /^\/[^/]+\/reels\/?$/.test(path);
  }

  function isExploreGrid(path) {
    return path === "/explore" || path === "/explore/";
  }

  let lastPath = null;
  function checkLocation() {
    const path = location.pathname;
    if (path === lastPath) return;
    lastPath = path;
    if (isReelsPath(path)) { location.replace("/"); return; }
    document.documentElement.classList.toggle("noreels-explore", isExploreGrid(path));
  }

  function stopStrayVideos() {
    if (!document.documentElement.classList.contains("noreels-explore")) return;
    document.querySelectorAll("main video").forEach((v) => {
      try { v.pause(); v.removeAttribute("src"); v.load(); } catch (e) {}
    });
  }

  // Πιάνει τις αλλαγές σελίδας του Instagram, που γίνονται χωρίς reload.
  for (const fn of ["pushState", "replaceState"]) {
    const orig = history[fn];
    history[fn] = function () { const r = orig.apply(this, arguments); checkLocation(); return r; };
  }

  injectCSS();
  checkLocation();
  new MutationObserver(() => { injectCSS(); checkLocation(); stopStrayVideos(); })
    .observe(document.documentElement, { childList: true, subtree: true });
  setInterval(checkLocation, 400);
  window.addEventListener("popstate", checkLocation);
})();
"""#
}
