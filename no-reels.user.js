// ==UserScript==
// @name         No Reels for Instagram
// @description  Κρύβει Reels, χορηγούμενα και προτεινόμενα από ξένους στο instagram.com. Οι αναρτήσεις φίλων μένουν όλες.
// @version      1.2.0
// @match        *://instagram.com/*
// @match        *://*.instagram.com/*
// @run-at       document-start
// @inject-into  content
// @grant        none
// ==/UserScript==

(function () {
  "use strict";
  if (window.__noReels) return;
  window.__noReels = true;

  // ---------- 1. CSS: κρύβει ό,τι έχει σχέση με Reels ----------
  const CSS = `
    a[href="/reels/"],
    a[href$="/reels/"],
    a:has(svg[aria-label="Reels"]),
    a:has(svg[aria-label="Reel"]) { display: none !important; }

    html.noreels-explore main a[href*="/p/"],
    html.noreels-explore main a[href*="/reel/"],
    html.noreels-explore main video { display: none !important; }

    .noreels-hidden { display: none !important; }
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

  // ---------- 3. Καθάρισμα του feed ----------
  // ΚΑΝΟΝΑΣ: οι αναρτήσεις από λογαριασμούς που ακολουθείς (φίλοι) μένουν ΠΑΝΤΑ, και τα βίντεό τους.
  // Κρύβουμε μόνο ό,τι σπρώχνει το Instagram από ξένους: χορηγούμενα, προτεινόμενα, προτεινόμενα reels.
  const AD_LABELS = [
    "sponsored", "χορηγούμενη", "χορηγούμενο", "χορηγούμενες",
    "suggested for you", "προτείνεται για εσάς", "προτείνεται για εσένα",
    "προτεινόμενα για εσάς", "προτεινόμενα για εσένα", "προτεινόμενη ανάρτηση",
    "suggested reels", "προτεινόμενα reels", "suggested posts", "προτεινόμενες αναρτήσεις"
  ];
  // Κουμπί «Ακολούθησε» μέσα σε ανάρτηση = λογαριασμός που ΔΕΝ ακολουθείς, άρα όχι φίλος.
  const FOLLOW_LABELS = ["follow", "ακολούθηση", "ακολουθήστε", "ακολούθησε"];

  // Βρίσκει το «κουτί» της ανάρτησης γύρω από ένα στοιχείο.
  function postOf(el) {
    const art = el.closest("article");
    if (art) return art;
    // Αν δεν υπάρχει <article>, ανεβαίνουμε μέχρι το στοιχείο που είναι παιδί μιας λίστας αναρτήσεων.
    let node = el;
    for (let i = 0; i < 12 && node && node.parentElement; i++) {
      const parent = node.parentElement;
      if (parent.tagName === "MAIN") return null;
      if (parent.children.length >= 3 && node.offsetHeight > 250) {
        // Ασφάλεια: ποτέ μην κρύψεις κάτι τόσο μεγάλο που να είναι όλο το feed.
        if (node.offsetHeight > window.innerHeight * 2.5) return null;
        if (node.querySelectorAll("video").length > 1) return null;
        return node;
      }
      node = parent;
    }
    return null;
  }

  function hide(el) {
    if (el && !el.classList.contains("noreels-hidden")) el.classList.add("noreels-hidden");
  }

  function cleanFeed() {
    if (location.pathname !== "/") return;   // μόνο στην αρχική (σπιτάκι)
    const main = document.querySelector("main");
    if (!main) return;

    main.querySelectorAll("span, a, div[role='button'], button").forEach((el) => {
      if (el.children.length > 1) return;
      const t = (el.textContent || "").trim().toLowerCase();
      if (t.length > 40) return;
      if (AD_LABELS.includes(t)) { hide(postOf(el)); return; }
      // «Ακολούθησε» μόνο μέσα σε ανάρτηση (όχι στις προτάσεις λογαριασμών πάνω-πάνω).
      if (FOLLOW_LABELS.includes(t) && el.closest("article")) hide(el.closest("article"));
    });

    // Ό,τι κρύφτηκε, να μην παίζει ήχο στο παρασκήνιο.
    main.querySelectorAll(".noreels-hidden video").forEach((v) => {
      try { v.pause(); v.muted = true; } catch (e) {}
    });
  }

  // ---------- Εκκίνηση ----------
  injectCSS();
  checkLocation();

  let scheduled = false;
  function tick() {
    scheduled = false;
    injectCSS();
    checkLocation();
    cleanFeed();
  }
  new MutationObserver(() => {
    if (!scheduled) { scheduled = true; requestAnimationFrame(tick); }
  }).observe(document.documentElement, { childList: true, subtree: true });
  setInterval(checkLocation, 400);
  window.addEventListener("popstate", checkLocation);
})();
