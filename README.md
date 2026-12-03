# GlucoseBuddy

Suomenkielinen Flutter-sovellus glukoosiarvojen ja arjen merkintöjen kirjaamiseen.

- **Profiili** näyttää nimen ja läheisen puhelinnumeron. Asetuksissa voi vaihtaa tummaan ulkoasuun. **Kirjaudu pankkitunnuksilla** avaa kirjautumisen esikatselun.
- **Seuranta** on valikon ensimmäinen näkymä. Mittauksen voi kirjata käsin tai tuoda CSV-tiedostosta.
- **Päiväkirja** tallentaa voinnin, ruokailun ja liikunnan. Ruokailun ja liikunnan lomakkeilla voi hakea ja valita useita vaihtoehtoja listasta sekä kirjoittaa omaa tekstiä. Valitun päivän tietoja voi tuoda Samsung Healthista.

Mittausputki laskee peräkkäiset päivät, joille on kirjattu vähintään yksi mittaus. Putki näkyy vielä tänään, jos viimeisin mittaus oli eilen. **Päivän vinkki** kuvaa valitun päivän kirjattuja arvoja. Kellopainike avaa ilmoitukset ja huomautukset kyseisen päivän tavoitealueen alituksista ja ylityksistä. Profiilin asetuksissa voi vaihtaa tavoitealueen. Oletusarvo 3,9–10 mmol/l vastaa Diabetesliiton yleistä tyypin 1 diabeteksen sensoriseurannan vertailualuetta. Ilmoitukset näkyvät sovelluksessa tallennetuista arvoista. [Diabetesliiton verensokeriseuranta](https://diabetes.fi/diabetestietoa/tyypin-1-diabetes/verensokeriseuranta/)

**Merkitse luetuiksi** kuittaa valitun päivän lukemattomat ilmoitukset. Kuittaus säilyy laitteella sovelluksen uudelleenkäynnistyksen jälkeen. Mittaukset näkyvät edelleen kuvaajassa ja päivän yhteenvedossa.

Glukoosikäyrän pisteet ovat tallennettuja mittauksia. Katkoviiva merkitsee yli 30 minuutin väliä ilman kirjattua arvoa. Seurannan yläosassa näkyy valitun päivän animoitu tsemppiviesti. 24 viestiä kiertävät glukoosin, liikkumisen, ruokailun ja arjen teemoissa. **Näytä merkit** avaa päivän mittausyhteenvedon, etenemispalkin ja kirjauspäivistä ansaitut merkit. Saavutetut merkit näkyvät pisimmän kirjatun putken perusteella.

## Ensimmäinen käynnistys

Käynnistä Android Studio -ohjelman **Device Managerista** Android-emulaattori tai liitä Android-puhelin USB-kaapelilla ja ota USB-virheenkorjaus käyttöön. Suorita sitten projektikansiossa:

```powershell
flutter pub get
flutter devices
flutter run
```

`flutter pub get` hakee riippuvuudet, `flutter devices` näyttää käytettävissä olevat laitteet ja `flutter run` asentaa sovelluksen valitulle laitteelle. iOS-version käynnistäminen vaatii Macin ja Xcoden. [Flutterin Android-ohje](https://docs.flutter.dev/platform-integration/android/setup) · [Flutterin iOS-ohje](https://docs.flutter.dev/platform-integration/ios/setup)

Paikallisen Android-asennuspaketin voi luoda komennolla `flutter build apk --release`. Paketti löytyy projektin kansiosta `build/app/outputs/flutter-apk/app-release.apk`. Projekti käyttää paikalliseen testiasennukseen Flutterin oletustestiavainta. Kauppajulkaisu vaatii oman allekirjoitusavaimen.

## Glukoosiarvojen tuonti

Valitse **Seuranta → Tuo sensorin CSV-tiedosto**. LibreView'sta voi ladata glukoosihistorian tiedostona. Tuonti käsittelee tunnistetut mmol/l-sarakkeet ja tuetut aikaleimat. [Abbottin LibreView-latausohje](https://www.freestyle.abbott/en-us/support/faq/apps/downloading-glucose-data-from-the-freestyle-libre-3-app.html)

Toisesta lähteestä tuotavan UTF-8-tiedoston voi muotoilla näin:

```csv
timestamp;glucose_mmol_l
2026-12-03T09:45:00+02:00;6,2
2026-12-03T10:00:00+02:00;6,5
```

Ilmoita yksiköksi mmol/l. Aikaleima voi olla ISO 8601 -muodossa, suomalaisessa muodossa `3.12.2026 9:45` tai englanninkielisessä kuukausi–päivä–vuosi-muodossa, jossa on AM/PM. Aikaleima ilman aikavyöhykettä tulkitaan puhelimen paikallisessa ajassa.

## Diabetes App Lab

1. Avaa **Seuranta → Avaa labra-aineisto → Hae labramittaukset**.
2. Syötä tiimiavaimesi sovelluksen avainkenttään. Sovellus käyttää avainta vain tähän HTTPS-hakuun.
3. Sovellus hakee enintään 100 historiallista CGM-tapahtumaa testipotilaalta P00001. Se muuntaa kelvolliset arvot mg/dl-yksiköstä mmol/l-yksikköön jakamalla ne 18:lla ja näyttää mittauksen tapahtuma-ajan. [Labran rajapintakuvaus](https://diabetes-app-lab-terveyssovellusten-ohjelmistotuotanto.2.rahtiapp.fi/api-docs) · [Glukoosikenttien kuvaus](https://diabetes-app-lab-terveyssovellusten-ohjelmistotuotanto.2.rahtiapp.fi/api/v1/datasets/synthetic-diabetes-v1/fields)

**Tuo labran JSON-tiedosto** lukee myös rajapinnasta valmiiksi ladatun vastauksen. Viimeisin onnistunut aineisto tallennetaan laitteelle labranäkymään, jossa sillä on oma kuvaaja, päivän vinkki ja huomautusikkuna. **Omat mittaukset** palaa henkilökohtaiseen seurantaan. Labramittaukset ovat synteettisiä ja pysyvät erillään henkilökohtaisesta mittausputkesta, päiväkirjasta ja jaettavista tiedoista.

## Samsung Health

1. Avaa Android 14:ssä tai uudemmassa **Samsung Health → Asetukset → Health Connect** ja salli haluamiesi tietojen jakaminen Health Connectiin.
2. Avaa GlucoseBuddyssa **Päiväkirja**, valitse päivä ja paina **Tuo päivä Samsung Healthista**. Hyväksy lukuluvat.
3. Tuodut arvot näkyvät Samsung Health -kortissa. **Vointi** näyttää päivän viimeisimmän sykkeen ja verenpaineen, **Ruokailu** ruokailumerkintöjen määrän ja kirjatut hiilihydraatit, ja **Liikunta** päivän askelmäärän sekä harjoitusten tiedot ja keston. Tuonti päivittää valitun päivän Samsung Health -tiedot. Käsin kirjatut merkinnät säilyvät.

Askelmäärän tuontiin tarvitaan **Askeleet**-lukuoikeus. Jos olet käyttänyt tuontia aiemmin, hyväksy uusi lupa seuraavan tuonnin yhteydessä. **Ei tuotu** näkyy, kun sovelluksella ei ole valitulle päivälle Samsung Healthista tuotua askelmäärää.

Näkyvät tiedot riippuvat Samsung Healthin synkronoinnista ja antamistasi luvista. Voit muuttaa luvat puhelimen Health Connect -asetuksissa. [Samsungin Health Connect -ohje](https://developer.samsung.com/health/blog/en/accessing-samsung-health-data-through-health-connect)

## Merkintöjen siirto puhelinten välillä

1. Valitse ensimmäisellä puhelimella **Jaa tiedot** ja siirrä JSON-tiedosto haluamallasi jakotavalla.
2. Tallenna tiedosto toiselle puhelimelle ja valitse **Profiili → Tuo tietoja toiselta laitteelta**.
3. Sovellus yhdistää mittaukset tunnisteiden perusteella. Päiväkirjassa kunkin päivän ja kategorian uusin tallennettu versio säilyy.

Tiedot tallennetaan puhelimen sovelluskansioon. Jaettava tiedosto sisältää glukoosiarvot ja päiväkirjamerkinnät. Nimi, läheisen numero ja ulkoasuasetus säilyvät paikallisina.

Sovellus tukee paikallista käyttöä, tiedostosiirtoa ja valitun päivän Samsung Health -tuontia. Bluetooth-sensoriyhteys, pankkitunnistautuminen ja automaattinen taustasynkronointi vaativat erilliset integraatiot. Glukoosiseuranta näyttää tallennetun historian.

## Mistä koodin lukeminen kannattaa aloittaa?

- [lib/main.dart](lib/main.dart) käynnistää sovelluksen, vaihtaa näkymiä ja yhdistää käyttöliittymän tallennukseen.
- [lib/screens.dart](lib/screens.dart) sisältää kolme näkymää ja glukoosikuvaajan. Flutterin **widget** on käyttöliittymän osa, esimerkiksi painike tai kokonainen näkymä.
- [lib/glucose_insights.dart](lib/glucose_insights.dart) laskee mittausputken ja päivän yhteenvedon.
- [lib/editors.dart](lib/editors.dart) sisältää lomakkeet ja kenttien tarkistukset.
- [lib/health_data.dart](lib/health_data.dart) kuvaa tallennettavat tiedot sekä muuntaa CSV- ja JSON-tiedostot sovelluksen merkinnöiksi.

`flutter analyze` tarkistaa lähdekoodin. `flutter test` suorittaa automaattiset testit.
