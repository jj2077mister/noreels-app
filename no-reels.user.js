// ==UserScript==
// @name         No Reels for Instagram
// @description  Κρύβει/μπλοκάρει τα Reels στο instagram.com. Η αναζήτηση δουλεύει, αλλά χωρίς το πλέγμα με Reels/Explore.
// @version      1.0.0
// @match        *://instagram.com/*
// @match        *://*.instagram.com/*
// @run-at       document-start
// @inject-into  content
// @grant        none
// ==/UserScript==

(function () {
  "use strict";

  // ---------- 1. CSS: κρύβει ό,τι έχει σχέση με Reels ----------
  const CSS = `
    /* Κουμπί/σύνδεσμος Reels στη μπάρα πλοήγησης και tab Reels στα προφίλ */
    a[href="/reels/"],
    a[href$="/reels/"],
    a:has(svg[aria-label="Reels"]),
    a:has(svg[aria-label="Reel"]) { display: none !important; }

    /* Posts στο feed που είναι Reels */
    article:has(a[href*="/reel/"]),
    article:has(a[href*="/reels/"]) { display: none !important; }

    /* Σελίδα Αναζήτησης/Explore: κρύβει ΟΛΟ το πλέγμα, αφήνει μόνο τη μπάρα αναζήτησης */
    html.noreels-explore main a[href*="/p/"],
    html.noreels-explore main a[href*="/reel/"],
    html.noreels-explore main video { display: none !important; }

    /* Οπουδήποτε αλλού: μικρογραφίες που οδηγούν σε reel */
    a[href*="/reel/"] { display: none !important; }
  `;

  function injectCSS() {
    if (document.getElementById("noreels-style")) return;
    const style = document.createElement("style");
    style.id = "noreels-style";
    style.textContent = CSS;
    (document.head || document.documentElement).appendChild(style);
  }

  // ---------- 2. Μπλοκάρισμα σελίδων Reels ----------
  function isReelsPath(path) {
    // /reels/, /reels/xxx, /reel/xxx, /username/reels/
    return /^\/reels?(\/|$)/.test(path) || /^\/[^/]+\/reels\/?$/.test(path);
  }

  function isExploreGrid(path) {
    // Η κεντρική σελίδα Explore (εκεί που βγαίνουν τα Reels κάτω από την αναζήτηση).
    // Τα /explore/search/, /explore/tags/ κ.λπ. μένουν.
    return path === "/explore" || path === "/explore/";
  }

  let lastPath = null;
  function checkLocation() {
    const path = location.pathname;
    if (path === lastPath) return;
    lastPath = path;

    if (isReelsPath(path)) {
      location.replace("/");
      return;
    }

    document.documentElement.classList.toggle("noreels-explore", isExploreGrid(path));
  }

  // ---------- 3. Σταμάτα κάθε video που ξεγλίστρησε σε Explore ----------
  function stopStrayVideos() {
    if (!document.documentElement.classList.contains("noreels-explore")) return;
    document.querySelectorAll("main video").forEach((v) => {
      try { v.pause(); v.removeAttribute("src"); v.load(); } catch (e) {}
    });
  }

  // ---------- Εκκίνηση ----------
  injectCSS();
  checkLocation();

  // Το Instagram αλλάζει σελίδα χωρίς reload, οπότε ελέγχουμε συνέχεια.
  const observer = new MutationObserver(() => {
    injectCSS();
    checkLocation();
    stopStrayVideos();
  });
  observer.observe(document.documentElement, { childList: true, subtree: true });
  setInterval(checkLocation, 400);
  window.addEventListener("popstate", checkLocation);
})();
