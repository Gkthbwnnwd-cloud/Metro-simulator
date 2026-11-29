// Icônes simples en SVG (traits épais, couleur du texte). Dessins originaux.
(function () {
  "use strict";

  // Chemins dans une grille de 24 × 24.
  const TRACES = {
    retour: '<path d="M10 5 3 12l7 7M4 12h17"/>',
    jouer: '<path d="M7 4v16l13-8z" fill="currentColor"/>',
    reprendre: '<path d="M4 12a8 8 0 1 0 2.4-5.7M4 4v5h5"/><path d="M10 9v6l5-3z" fill="currentColor"/>',
    train: '<rect x="5" y="3" width="14" height="14" rx="3"/><path d="M5 11h14M8 21l2-4M16 21l-2-4"/>' +
      '<circle cx="9" cy="14" r="0.6" fill="currentColor"/><circle cx="15" cy="14" r="0.6" fill="currentColor"/>',
    reglages: '<path d="M4 6h10M18 6h2M4 12h3M11 12h9M4 18h12M20 18h0"/>' +
      '<circle cx="16" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="18" cy="18" r="2"/>',
    aide: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .9-1 1.7v.5"/>' +
      '<circle cx="12" cy="17" r="0.8" fill="currentColor"/>',
    oui: '<path d="m4 12 5 5L20 6"/>',
    non: '<path d="M6 6l12 12M18 6 6 18"/>',
    plus: '<path d="M12 4v16M4 12h16"/>',
    moins: '<path d="M4 12h16"/>',
    son: '<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="M16 9a4 4 0 0 1 0 6M18.5 6.5a7.5 7.5 0 0 1 0 11"/>',
    muet: '<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="m16 9 5 6M21 9l-5 6"/>',
    recommencer: '<path d="M20 12a8 8 0 1 1-2.4-5.7M20 4v5h-5"/>',
    maison: '<path d="M3 11 12 4l9 7M6 9v11h12V9"/>',
    pause: '<path d="M8 5v14M16 5v14"/>',
    main: '<path d="M8 13V5.5a1.5 1.5 0 0 1 3 0V11m0-6.5a1.5 1.5 0 0 1 3 0V11m0-5a1.5 1.5 0 0 1 3 0v8' +
      'a7 7 0 0 1-7 7h-.5A6 6 0 0 1 5 17l-2-4a1.5 1.5 0 0 1 2.6-1.5L8 14"/>',
    commande: '<rect x="3" y="7" width="18" height="10" rx="3"/><path d="M8 10v4M6 12h4"/>' +
      '<circle cx="15.5" cy="11" r="0.8" fill="currentColor"/><circle cx="17.5" cy="13" r="0.8" fill="currentColor"/>',
    texte: '<path d="M4 7V5h12v2M10 5v14M7 19h6M14 12h6M17 12v7"/>',
    soleil: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5 19 19' +
      'M5 19l1.5-1.5M17.5 6.5 19 5"/>',
    phare: '<path d="M3 8h6a4 4 0 0 1 0 8H3z"/><path d="M14 9h7M14 12h7M14 15h7"/>',
    forme: '<rect x="3" y="13" width="7" height="7"/><path d="M17 3l4 7h-8z"/><circle cx="17" cy="17" r="3.5"/>',
    etoile: '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>',
    batterie: '<rect x="3" y="7" width="16" height="10" rx="2"/><path d="M21 10v4M6 10v4M9 10v4"/>',
    camera: '<path d="M3 12c2-3 4-3 6 0s4 3 6 0 4-3 6 0"/>',
    oeil: '<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
    telephone: '<rect x="2" y="6" width="20" height="12" rx="3"/><path d="M18 10v4"/>',
    ok: '<path d="m4 12 5 5L20 6"/>',
    lecture: '<path d="M4 6h10M4 10h10M4 14h6"/><path d="M15 13h2l3-3v10l-3-3h-2z"/>',
    interface: '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M2 9h20M17 12v4"/>',
    transparence: '<rect x="3" y="3" width="12" height="12" rx="1"/><rect x="9" y="9" width="12" height="12" rx="1" ' +
      'stroke-dasharray="2 2.5"/>',
    soustitres: '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M6 15h7M15 15h3M6 11h3M11 11h7"/>',
    image: '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="m3 17 5-5 4 4 3-3 6 6"/>' +
      '<circle cx="15.5" cy="8.5" r="1.5"/>',
    poubelle: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>',
    // Menu de départ (ligne, sens, station, heure, météo).
    ligne: '<circle cx="5" cy="12" r="2.5"/><circle cx="19" cy="12" r="2.5"/><path d="M7.5 12h9"/>',
    sens: '<path d="M3 12h17M14 6l6 6-6 6"/>',
    station: '<path d="M12 21s-6-6.2-6-11a6 6 0 0 1 12 0c0 4.8-6 11-6 11z"/><circle cx="12" cy="10" r="2"/>',
    horloge: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    nuage: '<path d="M7 18h10a4 4 0 0 0 0-8 6 6 0 0 0-11.5 1.5A3.3 3.3 0 0 0 7 18z"/>',
    pluie: '<path d="M7 14h10a4 4 0 0 0 0-8 6 6 0 0 0-11.5 1.5A3.3 3.3 0 0 0 7 14z"/><path d="M8 17l-1 3M12 17l-1 3M16 17l-1 3"/>',
    neige: '<path d="M12 3v18M4.2 7.5l15.6 9M4.2 16.5l15.6-9M9.5 4.5 12 6l2.5-1.5M9.5 19.5 12 18l2.5 1.5"/>',
    saison: '<path d="M5 19C5 10 11 5 20 4c-1 9-6 15-15 15z"/><path d="M5 19 13 11"/>'
  };

  // Renvoie le code SVG d'une icône (décorative : cachée aux lecteurs d'écran).
  function icone(nom) {
    const trace = TRACES[nom] || TRACES.ok;
    return '<svg class="icone" viewBox="0 0 24 24" width="24" height="24" aria-hidden="true" focusable="false" ' +
      'fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">' +
      trace + "</svg>";
  }

  window.MetroIcones = { icone: icone, noms: Object.keys(TRACES) };
})();
