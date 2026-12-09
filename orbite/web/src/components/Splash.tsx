import { useEffect, useRef, useState } from 'react';
import { Logo } from './Auth';

const BRAND_WORD = '/brand/super-essence-mot.png';
const BRAND_DOT = '/brand/super-essence-point.png';
const LS_SEEN = 'orbite.introSeen';

const seen = () => {
  try {
    return localStorage.getItem(LS_SEEN) === '1';
  } catch {
    return false;
  }
};
const markSeen = () => {
  try {
    localStorage.setItem(LS_SEEN, '1');
  } catch {
    /* ignore */
  }
};
const loadImg = (src: string) =>
  new Promise<HTMLImageElement>((res, rej) => {
    const i = new Image();
    i.onload = () => (i.decode ? i.decode().then(() => res(i), () => res(i)) : res(i));
    i.onerror = rej;
    i.src = src;
  });

/**
 * Intro studio : jouée UNIQUEMENT si les fichiers officiels du logo sont présents dans
 * web/public/brand/ (jamais redessinés ni chargés depuis internet). Sinon on passe directement
 * à l'écran de chargement ORBITE.
 */
export function StudioIntro({ onDone }: { onDone: () => void }) {
  const [imgs, setImgs] = useState<{ word: string; dot: string } | null>(null);
  const [out, setOut] = useState(false);
  const done = useRef(false);
  const finish = (played = false) => {
    if (done.current) return;
    done.current = true;
    if (played) markSeen();
    onDone();
  };
  useEffect(() => {
    Promise.all([loadImg(BRAND_WORD), loadImg(BRAND_DOT)])
      .then(() => setImgs({ word: BRAND_WORD, dot: BRAND_DOT }))
      .catch(() => finish(false));
  }, []);
  useEffect(() => {
    if (!imgs) return;
    const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const t1 = setTimeout(() => setOut(true), reduced ? 1200 : 2350);
    const t2 = setTimeout(() => finish(true), reduced ? 1550 : 2700);
    return () => {
      clearTimeout(t1);
      clearTimeout(t2);
    };
  }, [imgs]);
  if (!imgs) return <div className="studio" />;
  return (
    <div className={`studio ${out ? 'out' : ''}`} onClick={() => seen() && finish(true)} role="presentation">
      <div className="studio-logo">
        <img className="st-word" src={imgs.word} alt="SuperEssence" />
        <img className="st-dot" src={imgs.dot} alt="" />
        <span className="st-ring" />
        <span className="st-shine" style={{ WebkitMaskImage: `url(${imgs.word})`, maskImage: `url(${imgs.word})` }} />
      </div>
      <div className="st-label">STUDIO</div>
    </div>
  );
}

const LORE = [
  'Chaque cotation porte sa source, son heure et son état : rien n’est affiché sans provenance.',
  'Un satellite ne ment pas sur son orbite : ORBITE ne prétend jamais couvrir une place non vérifiée.',
  'L’argent du simulateur est virtuel ; les leçons, elles, sont bien réelles.',
  'Quand un flux se tait, ORBITE le dit : « flux interrompu » plutôt qu’un chiffre figé.',
];

/** Écran de chargement ORBITE : progression réelle (étapes de démarrage), bouton ≥ 48 px. */
export function LoadingScreen({ progress, step, ready, error, onEnter, onRetry }: { progress: number; step: string; ready: boolean; error: string | null; onEnter: () => void; onRetry: () => void }) {
  const [k, setK] = useState(0);
  useEffect(() => {
    const t = setInterval(() => setK((x) => (x + 1) % LORE.length), 3500);
    return () => clearInterval(t);
  }, []);
  return (
    <main className="boot">
      <div className="boot-mark"><Logo size={88} /></div>
      <h1>ORBITE</h1>
      <p className="boot-sub">Terminal multi-marchés</p>
      <div className="bar" role="progressbar" aria-valuemin={0} aria-valuemax={100} aria-valuenow={Math.round(progress)} aria-label="Chargement">
        <span style={{ width: `${progress}%` }} />
      </div>
      <p className="boot-step" aria-live="polite">{error ?? step}</p>
      <p className="boot-lore">{LORE[k]}</p>
      {error ? (
        <button className="btn primary big" onClick={onRetry}>Réessayer</button>
      ) : (
        <button className="btn primary big" onClick={onEnter} disabled={!ready}>{ready ? 'Ouvrir le terminal' : 'Chargement…'}</button>
      )}
    </main>
  );
}

const LS_ENTERED = 'orbite.entered';
/** Après une première entrée manuelle, le terminal s'ouvre directement dès que tout est prêt. */
export const alreadyEntered = () => {
  try {
    return localStorage.getItem(LS_ENTERED) === '1';
  } catch {
    return false;
  }
};
export const markEntered = () => {
  try {
    localStorage.setItem(LS_ENTERED, '1');
  } catch {
    /* ignore */
  }
};
