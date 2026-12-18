---
updated: 2026-01-01
---
# A vault szabályai ügynököknek

- Ebben a vaultban mindig magyarul írj, és magyarul válaszolj a tulajdonosnak.
- A `Home.md` jegyzetnél kezdj. Válaszd ki a feladathoz tartozó egyetlen hubot, olvasd el végig, utána csak az általa megnevezett jegyzeteket nyisd meg. Ne olvasd végig az egész vaultot.
- Minden új tényt abba a jegyzetbe ments, amelyhez tartozik, többnyire a hubba, dátummal és forrással: `(forrás, ÉÉÉÉ-HH-NN)`.
- Egyszerre több munkamenet is írhatja a vaultot: közvetlenül szerkesztés előtt olvasd újra a jegyzetet, csak a pontosan szándékolt sorokat változtasd meg (soha ne írj újra egy egész fájlt egy korábbi olvasás alapján), és a következő DEC-számot közvetlenül a sor hozzáadása előtt, a [[Decision log|Döntésnapló]] friss olvasásából vedd.
- Az elavult tényt a helyén cseréld le. Soha ne írj mellé egy második, ellentmondó sort.
- A tulajdonos minden döntése és preferenciája, a stílusjavításokat is beleértve, a feladat következő lépése előtt új sorként a [[Decision log|Döntésnapló]] tetejére kerül. Ha szabályt módosít, ugyanabban a lépésben írd át a szabály egy sorát a hubjában, és hivatkozz a DEC-számra. Az egyedi külső műveletek (közzététel, küldés, telepítés, költés, push, merge) jóváhagyásai a tulajdonos szavaival a [[Approval log|Jóváhagyási napló]] jegyzetbe kerülnek.
- Új jegyzetet csak olyan új tételhez hozz létre, amelyet a hub már felsorol, vagy ha a tulajdonos kéri. Adj neki frontmattert, és linkeld a hubból. Nincs helye valaminek? Kérdezz.
- Jegyzet törlése, összevonása, áthelyezése vagy átnevezése előtt kérdezz. Áthelyezéskor minden linket frissíteni kell.
- Soha ne tárolj jelszót, API-kulcsot, személyi, bank- vagy kártyaszámot. A szinkron nem commitolja a nyilvánvaló titkokat.
- Privát: `Personal/`. A git kihagyja, és soha nem hagyja el ezt a gépet. Csak akkor olvasd, ha a feladathoz kell, és soha ne exportáld.
- Jegyzetnevekben ne használd ezeket: `# | ^ : [ ] %%`, mert elrontják a linkeket.
- A linkeket az Obsidian módján írd: `[[Jegyzet]]` vagy `[[Jegyzet#Pontos címsorszöveg]]`. Vault-jegyzetre soha ne használj Markdown-linket vagy GitHub-stílusú horgonyt. Táblázatsorra a jegyzetet az azonosítóval mint felirattal linkeld: `[[Decision log|DEC-001]]`.
- Push, pull request és merge csak a `ship` paranccsal fut (egy hook letiltja a közvetlen parancsokat). A `ship --auto` merge-elheti azt a változást, amelyet a ship-szabályzat lefed; minden más a tulajdonos igenjére vár, utána `ship --merge`, és a jóváhagyás a [[Approval log|Jóváhagyási napló]] jegyzetbe kerül.
- A `Today.md` a napi eligazítás, amelyet a `vault-brief` minden reggel újraír; kézzel ne szerkeszd.
- Jegyzetek szerkesztése, átnevezése vagy áthelyezése után futtasd a `python3 .tools/check-links.py` parancsot, és javíts ki minden linket, amelyet jelez. Az időzített szinkron is futtatja, és asztali értesítést küld, ha egy link hibás.
