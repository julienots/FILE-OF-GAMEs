/**
 * Matrice de couverture. « verified » = intégration testée par ORBITE avec un vrai appel (date indiquée).
 * Tout le reste est « non vérifié » ou « non intégré » : jamais présenté comme couvert.
 */
export interface CoverageRow {
  category: string;
  venue: string;
  provider: string;
  providerId: string | null;
  verified: 'vérifié' | 'vérifié (clé démo, symboles limités)' | 'connecteur prêt, accès requis' | 'non intégré';
  dataType: string;
  latency: string;
  rights: string;
}

export const COVERAGE: CoverageRow[] = [
  { category: 'Crypto (paire sur plateforme)', venue: 'Coinbase Exchange', provider: 'Coinbase Exchange — flux public', providerId: 'coinbase', verified: 'vérifié', dataType: 'Dernier prix négocié, meilleur bid/ask, volume 24 h, bougies 1 min→1 j (agrégées en 4 h/1 sem/1 mois)', latency: 'Streaming WebSocket ; latence mesurée affichée (réception − horodatage Coinbase)', rights: 'Aucune clé pour les canaux ticker/heartbeat ; 10 req/s REST publique' },
  { category: 'Actions US', venue: 'Nasdaq (AAPL)', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'vérifié (clé démo, symboles limités)', dataType: 'Dernier prix (close courant), OHLC jour, volume jour ; pas de bid/ask ; bougies ajustées des divisions', latency: 'Interrogation REST toutes les 15 s+ (budget de crédits) ; « temps réel » selon l’offre fournisseur', rights: 'Clé TWELVEDATA_API_KEY ; offre Basic non licenciée pour usage commercial ou affichage à des tiers' },
  { category: 'ETF US', venue: 'Nasdaq (QQQ)', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'vérifié (clé démo, symboles limités)', dataType: 'Idem actions US', latency: 'Idem', rights: 'Idem' },
  { category: 'Devises', venue: 'Forex (EUR/USD)', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'vérifié (clé démo, symboles limités)', dataType: 'Prix INDICATIF (pas de dernier prix négocié, pas de bid/ask)', latency: 'Interrogation REST', rights: 'Clé Twelve Data' },
  { category: 'Crypto (cotation fournisseur)', venue: 'BTC/USD Twelve Data', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'vérifié (clé démo, symboles limités)', dataType: 'Prix d’une plateforme source indiquée par Twelve Data (ex. Binance)', latency: 'Interrogation REST', rights: 'Clé Twelve Data' },
  { category: 'Actions US (autres symboles)', venue: 'NYSE / Nasdaq', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'connecteur prêt, accès requis', dataType: 'Idem AAPL', latency: 'Interrogation REST', rights: 'Clé personnelle (Basic : 8 crédits/min, 800/jour)' },
  { category: 'Actions Europe', venue: 'Euronext, Xetra, LSE', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'connecteur prêt, accès requis', dataType: 'Recherche de symboles vérifiée (ex. AIR → XPAR, XETR) ; cotations non vérifiées', latency: 'Non mesurée ; temps réel UE annoncé à partir de l’offre Pro', rights: 'Offre Pro ou supérieure ; approbation commerciale supplémentaire hors US' },
  { category: 'Actions Asie', venue: 'Tokyo, Hong Kong', provider: 'Twelve Data', providerId: 'twelvedata', verified: 'connecteur prêt, accès requis', dataType: 'Non vérifié', latency: 'Non mesurée', rights: 'Offre Twelve Data couvrant ces places (non confirmé dans la documentation lue)' },
  { category: 'Indices', venue: '—', provider: 'Twelve Data (type Index)', providerId: 'twelvedata', verified: 'connecteur prêt, accès requis', dataType: 'Indice consultable seulement (non négociable dans ORBITE)', latency: 'Non mesurée', rights: 'Selon offre' },
  { category: 'Matières premières', venue: '—', provider: 'Aucun', providerId: null, verified: 'non intégré', dataType: 'Modèle prêt (spot / future / produit coté distincts)', latency: '—', rights: 'Fournisseur à choisir' },
  { category: 'Futures et options', venue: '—', provider: 'Aucun', providerId: null, verified: 'non intégré', dataType: 'Modèle prêt (échéance, multiplicateur, sous-jacent) ; pas de chaîne d’options ni de Greeks', latency: '—', rights: 'Licence données dérivés requise' },
  { category: 'Obligations et taux', venue: '—', provider: 'Aucun', providerId: null, verified: 'non intégré', dataType: 'Modèle prêt (échéance, devise, rendement)', latency: '—', rights: 'Fournisseur à choisir' },
  { category: 'Actualités', venue: 'BCE, Fed', provider: 'Flux RSS officiels', providerId: null, verified: 'vérifié', dataType: 'Titre, date, lien d’origine', latency: 'Cache 10 min', rights: 'Publics' },
  { category: 'Calendrier économique', venue: '—', provider: 'Aucun', providerId: null, verified: 'non intégré', dataType: '—', latency: '—', rights: 'Source à choisir' },
  { category: 'Simulation', venue: 'SIMULATION', provider: 'Générateur ORBITE', providerId: 'simulation', verified: 'vérifié', dataType: 'Données générées, statut SIMULATION', latency: '1 s', rights: '—' },
];
