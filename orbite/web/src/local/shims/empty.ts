// Modules serveur sans équivalent dans l'application (web-push, SDK IA, client pg) : jamais appelés en mode embarqué.
const fail = () => {
  throw new Error('Fonction réservée au serveur ORBITE');
};
export const setVapidDetails = fail;
export const sendNotification = fail;
class Unavailable {
  constructor() {
    fail();
  }
}
export const Pool = Unavailable;
export const Client = Unavailable;
export const types = { setTypeParser() {} };
export default Object.assign(Unavailable, { Pool: Unavailable, Client: Unavailable, types, setVapidDetails: fail, sendNotification: fail });
