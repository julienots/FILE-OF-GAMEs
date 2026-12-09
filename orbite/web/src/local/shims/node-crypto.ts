// Équivalents navigateur des fonctions node:crypto utilisées par le code serveur partagé.
import { sha256 } from '@noble/hashes/sha2.js';
import { bytesToHex, utf8ToBytes } from '@noble/hashes/utils.js';

export function createHash(alg: string) {
  if (alg !== 'sha256') throw new Error(`Hachage ${alg} indisponible dans l'application`);
  let data = '';
  const h = {
    update(s: string) {
      data += s;
      return h;
    },
    digest(enc: string) {
      if (enc !== 'hex') throw new Error('Encodage non pris en charge');
      return bytesToHex(sha256(utf8ToBytes(data)));
    },
  };
  return h;
}
export const randomUUID = () => crypto.randomUUID();
const unavailable = () => {
  throw new Error('Authentification par mot de passe inutile en mode embarqué');
};
export const randomBytes = unavailable;
export const scrypt = unavailable;
export const timingSafeEqual = unavailable;
export default { createHash, randomUUID, randomBytes, scrypt, timingSafeEqual };
