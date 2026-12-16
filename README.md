# NokiaSuite

Magyar nyelvű, natív macOS-alkalmazás a klasszikus Nokia 6310i (NPL-1) telefonhoz. Swift, AppKit és IOBluetooth segítségével, közvetlen Bluetooth-kapcsolaton működik. Független közösségi projekt, a Nokiához nem kapcsolódik hivatalosan.

## Fordítás és indítás

A kipróbált környezet Intel Mac, macOS Sequoia, Apple Command Line Tools és egy 5.51-es firmware-t futtató 6310i. A tesztekhez grafikus macOS-munkamenet szükséges.

```sh
./build.sh --test
open build/NokiaSuite.app
```

A helyi build ad hoc aláírást használ. Párosítsd a telefont a Mac Bluetooth-beállításaiban. Az alkalmazás a **Nokia 6310i** nevű párosított készüléket keresi. Csak egy ilyen nevű telefon legyen párosítva. Engedélyezd a kapcsolódást a telefonon. Először a **Készülék → Akku és óra** gombbal ellenőrizd az adatkapcsolatot.

## Funkciók

- A Logóstúdióban 78 × 21 pixeles operátorlogót szerkeszthetsz, menthetsz és tölthetsz fel.
- A Dallamok lapon RTTTL-t játszhatsz le és küldhetsz át. A telefonon válaszd a Mentés lehetőséget, majd a Macen az Ellenőrzést.
- A NetMonitor Pro a Macen mutatja a GSM-adatokat. A Virtuális Nokia a kiolvasott adatokból rajzol készenléti képet.
- A telefonkönyv és az SMS-tár támogatása részleges. Az olvasatlan üzenetek kimaradnak. A Java lap JAR/JAD ellenőrzésre és JAD készítésére szolgál.
- Az óra, ébresztő, hívások és üzenetküldés kezelése kísérleti. A hívások és az SMS-ek díjkötelesek lehetnek.

## Adatvédelem és korlátok

A helyi mentések titkosítatlanok. A munkaterület mentése nem teljes telefonmentés. A saját dallamok törlése az összes felhasználói dallamot érinti. A program előtte nyers másolatot ment a ~/NokiaSuite/Csengőhang-mentések mappába. Automatikus visszaállítás nincs. A törlést éles készüléken nem teszteltük. Az offline tesztek nem igazolják a telefonos írási műveleteket.

## Műszaki források

A protokoll megvalósításához felhasznált referenciák a [Gammu Nokia protokoll-leírása](https://docs.gammu.org/protocol/n6510.html), a [Gammu forráskódja](https://github.com/gammu/gammu/tree/master/libgammu) és a [Nokia 6310i kézikönyve](https://www.telefonguru.hu/manuals/nokia_6310i_hu.pdf). A fordításhoz nincs szükség Gammura.
