const _glucoseMessages = [
  'Jes, jokainen mittaus on yksi piste kuvaajallasi! Käyrä täydentyy omaan tahtiisi.',
  'Glukoosi vaihtelee päivän aikana. Hyvä, että seuraat, milloin omat arvosi muuttuvat.',
  'Yksittäinen lukema kertoo yhdestä hetkestä. Päivän kuvaaja auttaa näkemään kokonaisuuden.',
  'Hienoa, että pysähdyt katsomaan omia lukemiasi. Pienestä havainnosta voi olla iloa myöhemminkin.',
  'Kuvaajasta voi löytyä tuttuja hetkiä. Mitä huomasit tänään omassa arjessasi?',
  'Hyvä sinä! Jokainen kirjattu arvo auttaa muistamaan, miten päivä sujui.',
];

const _activityMessages = [
  'Jee, myös arkiliike ansaitsee merkinnän! Kirjaa halutessasi vaikka kävely tai pyöräily.',
  'Pieni kävely, tanssihetki tai kotitreeni kuuluu yhtä lailla päiväkirjaan. Mikä sopii sinun päivääsi?',
  'Kiva, että olet täällä! Voit kirjata liikuntahetkestä myös sen, miltä se tuntui.',
  'Askel kerrallaan riittää. Jos käytät Samsung Healthia, päivän askeleet voi tuoda päiväkirjaan.',
  'Salli itsellesi oma tahti. Päiväkirjaan mahtuvat niin aktiiviset kuin rauhallisetkin päivät.',
  'Löytyikö tänään liike, josta pidit? Kirjaa se, niin muistat sen seuraavallakin kerralla!',
];

const _mealMessages = [
  'Nam, päivän ateria ansaitsee oman rivinsä! Ruokavalikosta voi valita useita ruokia kerralla.',
  'Mikä maistui tänään? Pieni ruokamerkintä auttaa muistamaan aterian myöhemmin.',
  'Hyvä alku on kirjata se, minkä muistat. Aterian nimi tai kellonaika riittää merkinnän alkuun.',
  'Kotiruoka, eväät tai välipala matkan varrella. Kaikki mahtuvat päiväkirjaan!',
  'Oma suosikkiruoka kannattaa kirjata nimeltä. Sen tunnistaa myöhemmin yhdellä silmäyksellä.',
  'Hienosti tehty, kun varaat hetken arjen kirjaamiseen. Voit lisätä ateriamerkintään omat huomiosi.',
];

const _everydayMessages = [
  'Hei, hienoa että olet täällä! Voit jatkaa omaan tahtiisi.',
  'Anna itsellesi pieni ylävitonen. Hetki oman voinnin äärellä on jo hyvä alku!',
  'Jos eilinen jäi kirjaamatta, tänään voi jatkaa siitä, missä olet.',
  'Päiväkirjaan mahtuu muutakin kuin lukuja. Voit kirjata myös päivän kohokohdan.',
  'Tänäänkin riittää yksi pieni merkintä. Tee siitä juuri sinun näköisesi!',
  'Jee, yksi päivä kerrallaan! Kiireisenkin päivän voi kirjata parilla sanalla.',
];

String encouragementForDay(DateTime day) {
  const themes = [
    _glucoseMessages,
    _activityMessages,
    _mealMessages,
    _everydayMessages,
  ];
  final date = DateTime.utc(day.year, day.month, day.day);
  final dayNumber = date.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final theme = themes[dayNumber % themes.length];
  return theme[(dayNumber ~/ themes.length) % theme.length];
}
