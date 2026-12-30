/*
 * AccessAnalyzer – Landingpage: Umschaltung Hell/Dunkel
 *
 * Das dunkle Erscheinungsbild ist die Standardeinstellung (siehe style.css).
 * Eine bewusste Wahl merkt sich der Browser im localStorage; das Skript wird
 * im <head> vor dem Stylesheet geladen, damit das gespeicherte Thema schon
 * vor dem ersten Aufbau der Seite feststeht (kein Aufblitzen der falschen
 * Farben).
 *
 * Im Markup gehören dazu Schaltflächen mit dem Attribut data-thema-knopf.
 * Die Beschriftung für die Barrierefreiheit (aria-label/title) beschreibt,
 * wohin der Klick führt, und steht in data-text-hell bzw. data-text-dunkel.
 */
(function () {
  "use strict";

  var SCHLUESSEL = "accessklar-thema";
  var wurzel = document.documentElement;

  function gespeichertesThema() {
    try {
      return window.localStorage.getItem(SCHLUESSEL) === "hell" ? "hell" : "dunkel";
    } catch (e) {
      // Ohne Zugriff auf den Speicher bleibt es beim Standard (dunkel).
      return "dunkel";
    }
  }

  function anwenden(thema) {
    if (thema === "hell") {
      wurzel.setAttribute("data-thema", "hell");
    } else {
      // Ohne Attribut greift das dunkle Standardthema aus style.css.
      wurzel.removeAttribute("data-thema");
    }
  }

  var aktuell = gespeichertesThema();
  anwenden(aktuell);

  function beschriften(knopf, thema) {
    var text = thema === "hell"
      ? knopf.getAttribute("data-text-dunkel")
      : knopf.getAttribute("data-text-hell");
    if (!text) { return; }
    knopf.setAttribute("aria-label", text);
    knopf.setAttribute("title", text);
  }

  function verbinden() {
    var knoepfe = document.querySelectorAll("[data-thema-knopf]");
    for (var i = 0; i < knoepfe.length; i++) {
      (function (knopf) {
        beschriften(knopf, aktuell);
        knopf.addEventListener("click", function () {
          aktuell = aktuell === "hell" ? "dunkel" : "hell";
          anwenden(aktuell);
          try {
            window.localStorage.setItem(SCHLUESSEL, aktuell);
          } catch (e) {
            // Nicht speicherbar: Die Wahl gilt nur für diese Seite.
          }
          for (var j = 0; j < knoepfe.length; j++) {
            beschriften(knoepfe[j], aktuell);
          }
        });
      })(knoepfe[i]);
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", verbinden);
  } else {
    verbinden();
  }
})();
