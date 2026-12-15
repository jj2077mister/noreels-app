// ==UserScript==
// @name         No Reels for Instagram
// @description  Κρύβει Reels, χορηγούμενα και προτεινόμενα από ξένους στο instagram.com. Οι αναρτήσεις φίλων μένουν όλες.
// @version      1.5.0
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
    const prev = lastPath;
    lastPath = path;
    if (isReelsPath(path)) {
      // Ένα Reel που σου έστειλε φίλος στα μηνύματα ανοίγει. Αν σκρολάρεις σε επόμενο, γυρνάς στην αρχική.
      const fromDirect = prev && prev.indexOf("/direct") === 0;
      const hasCode = /^\/reels?\/[^/]+/.test(path) || /^\/[^/]+\/reel\/[^/]+/.test(path);
      if (!(fromDirect && hasCode)) { location.replace("/"); return; }
    }
    document.documentElement.classList.toggle("noreels-explore", isExploreGrid(path));
  }

  // ---------- 3. Καθάρισμα του feed ----------
  // ΚΑΝΟΝΑΣ: οι αναρτήσεις από λογαριασμούς που ακολουθείς (φίλοι) μένουν ΠΑΝΤΑ, και τα βίντεό τους.
  // Κρύβουμε μόνο ό,τι σπρώχνει το Instagram από ξένους: χορηγούμενα, προτεινόμενα, προτεινόμενα reels.

  // Πεζά και χωρίς τόνους, για να πιάνει κάθε παραλλαγή (Προτεινόμενες/προτείνεται/Suggested...).
  function norm(t) {
    return (t || "").replace(/[\u2018\u2019]/g, "'").trim().toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
  }
  // Ακριβείς ετικέτες (όχι «αρχίζει από»), για να μην πιάσει ποτέ λεζάντα φίλου.
  const AD_LABELS = new Set([
    "sponsored", "χορηγουμενη", "χορηγουμενο", "χορηγουμενες", "χορηγουμενη αναρτηση",
    "χορηγουμενη δημοσιευση", "suggested", "suggested for you", "suggested post",
    "προτεινομενη", "προτεινομενο", "προτεινομενη αναρτηση", "προτεινομενη δημοσιευση",
    "προτεινεται για εσας", "προτεινεται για εσενα", "προτεινομενα για εσας",
    "προτεινομενα για εσενα", "προτεινομενες για εσας", "προτεινομενες για εσενα",
    "suggested reels", "προτεινομενα reels", "paid partnership", "συνεργασια επι πληρωμη"
  ]);
  function isAdLabel(t) { return AD_LABELS.has(t); }

  // Το σημάδι «Είστε ενημερωμένοι»: ό,τι έρχεται μετά είναι προτεινόμενο από ξένους.
  const CAUGHT_UP = [
    "you're all caught up", "youre all caught up", "you've completely caught up",
    "ειστε πλεον ενημερωμενοι", "ειστε ενημερωμενοι", "εχετε ενημερωθει", "ενημερωθηκατε",
    "suggested posts", "προτεινομενες δημοσιευσεις", "προτεινομενες αναρτησεις"
  ];
  function isCaughtUp(t) { return CAUGHT_UP.some((p) => t.startsWith(p)); }
  // Κουμπί «Ακολούθησε» μέσα σε ανάρτηση = λογαριασμός που ΔΕΝ ακολουθείς, άρα όχι φίλος.
  const FOLLOW_LABELS = ["follow", "ακολουθηση", "ακολουθηστε", "ακολουθησε"];

  // Βρίσκει το «κουτί» της ανάρτησης γύρω από ένα στοιχείο.
  function postOf(el) {
    const art = el.closest("article");
    if (art) return art;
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

    let marker = null;
    main.querySelectorAll("span, h1, h2, h3, h4, a, div[role='button'], button").forEach((el) => {
      if (el.children.length > 2) return;
      const t = norm(el.textContent);
      if (!t || t.length > 60) return;
      // Το σημάδι δεν είναι ποτέ μέσα σε ανάρτηση (εκεί είναι οι λεζάντες των φίλων).
      if (!marker && !el.closest("article") && isCaughtUp(t)) { marker = el; return; }
      if (isAdLabel(t)) { hide(postOf(el)); return; }
      if (FOLLOW_LABELS.includes(t)) {
        const post = el.closest("article");
        if (post) hide(post);
      }
    });

    // Μετά το «Είστε ενημερωμένοι»: όλα όσα ακολουθούν είναι προτεινόμενα, κρύψ' τα.
    if (marker) {
      main.querySelectorAll("article").forEach((a) => {
        if (marker.compareDocumentPosition(a) & Node.DOCUMENT_POSITION_FOLLOWING) hide(a);
      });
      // Αν οι αναρτήσεις δεν είναι <article>, κρύψε τα επόμενα «κουτιά» στη λίστα.
      let box = marker;
      for (let i = 0; i < 12 && box.parentElement && box.parentElement.tagName !== "MAIN"; i++) {
        if (box.parentElement.children.length >= 3) break;
        box = box.parentElement;
      }
      let next = box.nextElementSibling;
      while (next) { if (next.offsetHeight > 150) hide(next); next = next.nextElementSibling; }
    }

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
    unmuteVideos();
  }

  // Ήχος από μόνο του: το Instagram ξεκινάει τα βίντεο σε σίγαση, εδώ την αφαιρούμε.
  function unmuteVideos() {
    document.querySelectorAll("video").forEach((v) => {
      if (v.closest(".noreels-hidden")) return;
      if (v.muted && !v.dataset.noreelsUnmuted) {
        v.dataset.noreelsUnmuted = "1";
        try { v.muted = false; v.volume = 1; } catch (e) {}
      }
    });
  }
  new MutationObserver(() => {
    if (!scheduled) { scheduled = true; requestAnimationFrame(tick); }
  }).observe(document.documentElement, { childList: true, subtree: true });
  setInterval(checkLocation, 400);
  window.addEventListener("popstate", checkLocation);
})();
