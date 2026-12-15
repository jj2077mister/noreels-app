// Το ίδιο script με το notube.js, αλλά μέσα στο app.
enum NoTubeScript {
    static let source = #"""
(function () {
  "use strict";
  if (window.__noTube) return;
  window.__noTube = true;

  // ---------- 1. Αφαίρεση διαφημίσεων από τα δεδομένα πριν φτάσουν στον player ----------
  var AD_KEYS = ["adPlacements", "adSlots", "playerAds", "adBreakHeartbeatParams"];
  function strip(o) {
    if (o && typeof o === "object") {
      for (var i = 0; i < AD_KEYS.length; i++) {
        if (AD_KEYS[i] in o) { try { delete o[AD_KEYS[i]]; } catch (e) {} }
      }
      if (o.playerResponse) strip(o.playerResponse);
    }
    return o;
  }
  var origParse = JSON.parse;
  JSON.parse = function () { return strip(origParse.apply(this, arguments)); };
  var origJson = Response.prototype.json;
  Response.prototype.json = function () { return origJson.apply(this, arguments).then(strip); };
  var pr;
  try {
    Object.defineProperty(window, "ytInitialPlayerResponse", {
      configurable: true,
      get: function () { return pr; },
      set: function (v) { pr = strip(v); }
    });
  } catch (e) {}

  // ---------- 2. CSS: κρύβει διαφημιστικά πλαίσια και Shorts ----------
  var CSS = [
    "ytm-promoted-sparkles-web-renderer", "ytm-promoted-video-renderer", "ytm-companion-slot",
    "ad-slot-renderer", "ytm-ad-slot-renderer", "ytm-in-feed-ad-layout-renderer",
    "ytm-statement-banner-renderer", "#player-ads", ".ytp-ad-module", ".ytp-ad-overlay-container",
    "ytm-reel-shelf-renderer", "ytm-shorts-lockup-view-model", "ytm-shorts-lockup-view-model-v2",
    "ytm-rich-section-renderer:has(ytm-reel-shelf-renderer)",
    "ytm-item-section-renderer:has(ytm-reel-shelf-renderer)",
    "ytm-rich-item-renderer:has(a[href^='/shorts/'])",
    "ytm-video-with-context-renderer:has(a[href^='/shorts/'])",
    "ytm-compact-video-renderer:has(a[href^='/shorts/'])"
  ].join(",") + "{display:none !important}";

  function addCSS() {
    if (document.getElementById("notube-style")) return;
    var s = document.createElement("style");
    s.id = "notube-style";
    s.textContent = CSS;
    (document.head || document.documentElement).appendChild(s);
  }

  // ---------- 3. Shorts: ανοίγουν ως κανονικό βίντεο, και το κουμπί Shorts κρύβεται ----------
  function fixShorts() {
    var m = location.pathname.match(/^\/shorts\/([^\/?#]+)/);
    if (m) { location.replace("/watch?v=" + m[1]); return; }
    document.querySelectorAll("ytm-pivot-bar-item-renderer").forEach(function (el) {
      if ((el.textContent || "").trim().toLowerCase() === "shorts") el.style.display = "none";
    });
  }

  // ---------- 4. Διαφήμιση που πέρασε: σίγαση, πήδημα στο τέλος, πάτημα στο «Παράλειψη» ----------
  var adMuted = false;
  function skipAds() {
    var p = document.querySelector("#movie_player, .html5-video-player");
    var v = document.querySelector("video");
    var ad = p && p.classList.contains("ad-showing");
    if (ad) {
      if (v) {
        try {
          v.muted = true;
          adMuted = true;
          if (isFinite(v.duration) && v.duration > 0) v.currentTime = v.duration;
        } catch (e) {}
      }
      var b = document.querySelector(".ytp-ad-skip-button, .ytp-skip-ad-button, .ytp-ad-skip-button-modern, .ytp-ad-skip-button-container button");
      if (b) b.click();
    } else if (adMuted && v) {
      try { v.muted = false; } catch (e) {}
      adMuted = false;
    }
  }

  // ---------- 5. Να συνεχίζει να παίζει όταν κλειδώνεις την οθόνη ή βγαίνεις από το app ----------
  try {
    Object.defineProperty(document, "hidden", { configurable: true, get: function () { return false; } });
    Object.defineProperty(document, "visibilityState", { configurable: true, get: function () { return "visible"; } });
  } catch (e) {}
  document.addEventListener("visibilitychange", function (e) { e.stopImmediatePropagation(); }, true);
  window.addEventListener("blur", function (e) { e.stopImmediatePropagation(); }, true);

  // ---------- Εκκίνηση ----------
  addCSS();
  fixShorts();
  setInterval(function () { addCSS(); fixShorts(); skipAds(); }, 500);
})();
"""#
}
