"""Palettes et réglages par arène (couleurs sRVB 0..1)."""
def h(x): return tuple(int(x[i:i+2], 16) / 255 for i in (0, 2, 4))
B = {
 "clairiere": dict(roche=h("a89f92"), bois=h("9a6b48"), haie=(h("9ccb4a"), h("1f5a36")), fond=[(h("8fc24a"), h("1d5236")), (h("b3cf52"), h("2f6236"))], tronc=h("8a6248"),
    sol=[h("93ad5a"), h("86a252"), h("a2b866")], terre=[h("c9ad7c"), h("bd9d6c"), h("d6bd8e")], sousbois=h("4f6b3c"), rive=h("b89c6c"), brin=(h("b8cc72"), h("6f9145")), fleurs=[h("fff6e0"), h("ffd257"), h("e9a5d8")], herbe=(h("b4d44e"), h("3f7a34")), semis="fleurs", feuille_fond="losange"),
 "automne": dict(roche=h("9c8b80"), bois=h("8d5c3e"), haie=(h("eda845"), h("9a4a2a")), fond=[(h("f0a032"), h("8a3420")), (h("e2632f"), h("6d2226")), (h("f3c545"), h("9a5320"))], tronc=h("6f4a3a"),
    sol=[h("b3a65e"), h("a39a54"), h("c4b56c")], terre=[h("bd9470"), h("ae8462"), h("cda680")], sousbois=h("6e4a30"), rive=h("8f6b4a"), brin=(h("d6b765"), h("8f7038")), fleurs=[h("e8792f"), h("d9482f"), h("f2bd3e")], herbe=(h("e8c65a"), h("8a6428")), semis="feuilles", feuille_fond="losange"),
 "marais": dict(roche=h("8f93aa"), bois=h("6b5468"), haie=(h("5cc9ae"), h("2c4a78")), fond=[(h("3d9c98"), h("1a2850")), (h("7a62b8"), h("241f4e"))], tronc=h("54465e"),
    sol=[h("6f9688"), h("63897c"), h("7da594")], terre=[h("a39ab0"), h("958ba4"), h("b3aabd")], sousbois=h("34485a"), rive=h("5c5a70"), brin=(h("86b59c"), h("3e625e")), fleurs=[h("7ff5e2"), h("c79bff"), h("ff9be0")], herbe=(h("62d1a8"), h("1f5560")), semis="lueurs", feuille_fond="losange"),
 "givre": dict(roche=h("8d95ab"), bois=h("7c5d52"), haie=(h("74ad9e"), h("30586a")), fond=[(h("5b9488"), h("1c4152")), (h("6da396"), h("234c5a"))], tronc=h("6a5049"),
    sol=[h("dfe6f1"), h("d0dbeb"), h("ecf0f7")], terre=[h("b9bccb"), h("a9afc2"), h("c8cad6")], sousbois=h("a9bad2"), rive=h("c3d2e4"), brin=(h("f6f9fd"), h("a9bed6")), fleurs=[h("ff8fa3"), h("ffffff"), h("9fd2ff")], herbe=(h("e6f2f7"), h("6f9fae")), fond_sol=.8, semis="neige", feuille_fond="losange", neige=1),
 "chene": dict(roche=h("7f8396"), bois=h("7c5c50"), haie=(h("7fbe6c"), h("2c5558")), fond=[(h("5c9f66"), h("1a3a48")), (h("7bab5a"), h("25464a"))], tronc=h("5f4a4a"),
    sol=[h("7d9d70"), h("719266"), h("8cab7b")], terre=[h("9c8c7c"), h("8f7f71"), h("ab9b89")], sousbois=h("35503f"), rive=h("7d7264"), brin=(h("9dba7c"), h("51724f")), fleurs=[h("fff0b8"), h("cfe0ff"), h("ffc9d8")], herbe=(h("9ccf68"), h("2c5a42")), semis="fleurs", feuille_fond="losange"),
}
