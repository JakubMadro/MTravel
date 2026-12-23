# MTravel

Aplikacja na iPhone'a, która pilnuje kolejki kierowców we wspólnych przejazdach, na przykład w dojazdach do pracy. Każdy ma konto, a cała grupa widzi te same przejazdy.

## Jak liczona jest kolejka

- Kierowca dostaje **+1** za każdego pasażera, a każdy pasażer **−1**. Suma w grupie zawsze wynosi zero.
- Następny prowadzi ten z jadących, kto ma najniższy bilans. Przy remisie jedzie osoba, która najdawniej prowadziła.
- Osoby bez auta nie są proponowane jako kierowcy, ale ich przejazdy liczą się do bilansu.
- Do grupy można dodać też kogoś, kto nie ma aplikacji. Jeśli dołączy później, wybierze swoje imię z listy.

## Uruchomienie

Potrzebny jest Mac z Xcode 26 lub nowszym. Aplikacja działa na iOS 17 i nowszych.

1. Pobierz `GoogleService-Info.plist` z konsoli Firebase (aplikacja iOS `com.jakubmadro.mtravel`) i włóż go do katalogu `MTravel`. Git go pomija, bo repozytorium jest publiczne.
2. Otwórz `MTravel.xcodeproj`, wybierz symulator iPhone'a i naciśnij ⌘R.
3. Na własnym telefonie: w ustawieniach targetu MTravel, w zakładce Signing & Capabilities, wybierz swój Team.

## Firebase

W projekcie Firebase muszą być włączone logowanie „Email/Password” i baza Firestore. Reguły dostępu są w `firebase/firestore.rules`. Trzeba je wysłać na serwer przed pierwszym użyciem i po każdej zmianie. Można je wkleić w konsoli (Firestore Database, zakładka Rules) albo wysłać z terminala:

```sh
cd firebase
npm ci
npx firebase login
npx firebase deploy --only firestore:rules --config ../firebase.json --project ID_PROJEKTU
```

## Testy

Node 24 i Java 25 uruchamiają lokalne emulatory Firebase. Żaden test nie łączy się z prawdziwym projektem.

- Reguły dostępu: `npm test` w katalogu `firebase`.
- Test interfejsu wymaga działających emulatorów: `firebase/node_modules/.bin/firebase emulators:start --project demo-mtravel --only auth,firestore`, a potem ⌘U w Xcode.
