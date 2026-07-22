const { Document, Packer, Paragraph, TextRun, HeadingLevel, Table, TableRow, TableCell, WidthType, ShadingType, AlignmentType, BorderStyle } = require("docx");
const fs = require("fs");

const BLUE = "2C7FB8", DARK = "1F4E79";
const H = (t, lvl) => new Paragraph({ text: t, heading: lvl, spacing: { before: 240, after: 120 } });
const P = (t) => new Paragraph({ children: [new TextRun(t)], spacing: { after: 120 } });
const B = (t) => new Paragraph({ children: [new TextRun({ text: t })], bullet: { level: 0 }, spacing: { after: 60 } });

function table(headers, rows, widths) {
  const tw = widths.reduce((a, b) => a + b, 0);
  const hc = headers.map((h, i) => new TableCell({
    width: { size: widths[i], type: WidthType.DXA },
    shading: { type: ShadingType.CLEAR, fill: DARK },
    children: [new Paragraph({ children: [new TextRun({ text: h, bold: true, color: "FFFFFF" })] })]
  }));
  const dr = rows.map((r, ri) => new TableRow({
    children: r.map((c, i) => new TableCell({
      width: { size: widths[i], type: WidthType.DXA },
      shading: { type: ShadingType.CLEAR, fill: ri % 2 ? "EAF1F7" : "FFFFFF" },
      children: [new Paragraph({ children: [new TextRun(String(c))] })]
    }))
  }));
  return new Table({ columnWidths: widths, width: { size: tw, type: WidthType.DXA },
    rows: [new TableRow({ tableHeader: true, children: hc }), ...dr] });
}

const doc = new Document({
  styles: { default: { document: { run: { font: "Calibri", size: 22 } } } },
  sections: [{
    properties: { page: { size: { width: 12240, height: 15840 } } },
    children: [
      new Paragraph({ children: [new TextRun({ text: "Analyse de données de santé — Cameroun", bold: true, size: 40, color: DARK })], spacing: { after: 60 } }),
      new Paragraph({ children: [new TextRun({ text: "De la donnée brute au dashboard final — Rapport d'analyse", italics: true, size: 24, color: BLUE })], spacing: { after: 60 } }),
      new Paragraph({ children: [new TextRun({ text: "Programme de santé publique · Ministère de la Santé · Données de consultations 2025", size: 18, color: "666666" })], spacing: { after: 240 }, border: { bottom: { style: BorderStyle.SINGLE, size: 6, color: BLUE, space: 6 } } }),

      H("1. Contexte et objectif", HeadingLevel.HEADING_1),
      P("Analyste junior dans un programme de santé publique au Cameroun, la mission consiste à transformer un jeu de consultations « sale » collecté dans plusieurs centres de santé en informations exploitables : dirty data → clean data → business insights. Ce rapport présente le nettoyage réalisé, les réponses aux questions métier et les recommandations."),

      H("2. Nettoyage des données (data cleaning)", HeadingLevel.HEADING_1),
      P("Le dataset brut contenait 10 300 lignes et 12 colonnes, avec tous les défauts annoncés. Voici les problèmes détectés et le traitement appliqué :"),
      table(
        ["Problème", "Détail constaté", "Traitement"],
        [
          ["Doublons", "232 lignes 100 % identiques + 68 patient_id dupliqués", "Suppression → 10 000 lignes uniques"],
          ["Fautes de frappe (région)", "17 libellés (LITTORAL, litoral, SW, sud ouest, Ctr, centre, CENTER…)", "Harmonisation → 10 régions valides"],
          ["Catégories genre", "8 formes (male, M, Masculin, F, Feminin…)", "Harmonisation → Male / Female"],
          ["Dates incohérentes", "2 formats mélangés (AAAA-MM-JJ et JJ/MM/AAAA)", "Parsing des deux formats → 0 date invalide"],
          ["Âges aberrants", "50 valeurs hors [0-120] (min -5, max 222)", "Mises en NA"],
          ["Coûts aberrants", "16 négatifs + 34 extrêmes (jusqu'à 50 000)", "Mis en NA"],
          ["Valeurs manquantes", "région, genre, diagnostic, coût, assurance", "Conservées (exclues au cas par cas, pas d'imputation à l'aveugle)"],
        ],
        [2300, 4300, 3400]
      ),
      P("Résultat : un dataset propre de 10 000 consultations, avec les 10 régions réelles du Cameroun et des catégories cohérentes."),

      H("3. Réponses aux questions métier", HeadingLevel.HEADING_1),

      H("Q1 — Volume de consultations par région", HeadingLevel.HEADING_2),
      P("Les consultations sont réparties de façon assez homogène entre les 10 régions (≈ 900 à 1 015 chacune). L'Adamaoua enregistre le plus fort volume (1 015), le Sud-Ouest le plus faible (909)."),

      H("Q2 — Pathologies les plus fréquentes", HeadingLevel.HEADING_2),
      table(["Diagnostic", "Nombre de cas"],
        [["Anémie","1 121"],["Malnutrition","1 087"],["Infection Respiratoire","1 057"],["Paludisme","1 053"],["Tuberculose","1 049"],["Typhoïde","1 048"],["Diarrhée","1 042"],["Diabète","1 026"],["Hypertension","1 017"]],
        [5000, 3000]),
      P("L'anémie et la malnutrition dominent, suivies de près par les maladies infectieuses (infections respiratoires, paludisme, tuberculose, typhoïde, diarrhée)."),

      H("Q3 — Coût moyen de traitement par diagnostic", HeadingLevel.HEADING_2),
      table(["Diagnostic", "Coût moyen ($)"],
        [["Diabète","29,73"],["Tuberculose","27,99"],["Hypertension","22,13"],["Typhoïde","18,22"],["Infection Respiratoire","15,08"],["Malnutrition","14,14"],["Paludisme","12,11"],["Anémie","10,30"],["Diarrhée","8,10"]],
        [5000, 3000]),
      P("Les maladies chroniques (diabète, hypertension) et la tuberculose sont les plus coûteuses par consultation ; les affections aiguës courantes (diarrhée, anémie) sont les moins chères."),

      H("Q4 — Rupture de médicaments (stockout)", HeadingLevel.HEADING_2),
      P("Taux de rupture global : 18,0 % des consultations. Par région, l'Est (20,2 %), le Centre (20,1 %) et le Sud (19,9 %) sont les plus touchés ; le Nord-Ouest (15,5 %) et le Littoral (15,7 %) le moins."),

      H("Q5 — Couverture assurance", HeadingLevel.HEADING_2),
      P("64,8 % des patients ne sont pas assurés (Uninsured) contre 35,2 % assurés — une couverture faible qui pèse directement sur les patients pour les pathologies coûteuses."),

      H("Q6 — Profil démographique", HeadingLevel.HEADING_2),
      P("Répartition équilibrée entre les sexes (4 794 femmes / 4 706 hommes). Âge moyen 30 ans (médiane 30, écart-type 17,3), population globalement jeune s'étalant de 0 à 95 ans."),

      H("Q7 — Charge financière", HeadingLevel.HEADING_2),
      P("Coût total facturé sur la période : ≈ 164 300 $. Coût moyen par consultation 17,39 $ (médiane 16,36 $), soit une distribution resserrée après retrait des valeurs aberrantes."),

      H("4. Statistiques descriptives (synthèse)", HeadingLevel.HEADING_1),
      table(["Indicateur", "Âge (ans)", "Coût ($)"],
        [["Moyenne","30,0","17,39"],["Médiane","30,0","16,36"],["Écart-type","17,3","8,68"],["Min","0","2,00"],["Max","95","45,19"]],
        [3000, 2500, 2500]),
      P("Les consultations sont réparties uniformément sur l'année (≈ 800-880 par mois), sans forte saisonnalité marquée."),

      H("5. Recommandations (data → décision)", HeadingLevel.HEADING_1),
      B("Approvisionnement : cibler en priorité l'Est, le Centre et le Sud, où les ruptures de médicaments dépassent 20 %, pour sécuriser la chaîne logistique."),
      B("Couverture santé : lancer des campagnes d'enrôlement à l'assurance, en priorité pour les pathologies coûteuses (diabète, tuberculose, hypertension) qui exposent le plus les non-assurés."),
      B("Prévention : maintenir dépistage et prévention des maladies transmissibles (paludisme, typhoïde, diarrhée, tuberculose) qui restent très fréquentes, ainsi que la lutte contre l'anémie et la malnutrition."),
      B("Qualité des données à la source : imposer des listes déroulantes (région, genre, diagnostic), un format de date unique et des contrôles de saisie (âge, coût) pour éviter la ré-apparition des erreurs corrigées ici."),

      new Paragraph({ children: [new TextRun({ text: "Livrables associés : script R complet (analyse_sante_cameroun.R) et dataset nettoyé (consultations_clean.csv).", italics: true, size: 18, color: "666666" })], spacing: { before: 240 } }),
    ]
  }]
});

Packer.toBuffer(doc).then(b => { fs.writeFileSync("/sessions/confident-pensive-fermat/mnt/outputs/Rapport_Analyse_Sante_Cameroun.docx", b); console.log("written", b.length); });
