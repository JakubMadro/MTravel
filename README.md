# MTravel

Aplikacja na iPhone'a, która pilnuje kolejki kierowców we wspólnych przejazdach, na przykład w dojazdach do pracy.

## Jak liczona jest kolejka

- Kierowca dostaje **+1** za każdego pasażera, a każdy pasażer **−1**. Suma w grupie zawsze wynosi zero.
- Następny prowadzi ten z jadących, kto ma najniższy bilans. Przy remisie jedzie osoba, która najdawniej prowadziła.
- Osoby bez auta nie są proponowane jako kierowcy, ale ich przejazdy liczą się do bilansu.

Dane są zapisywane tylko na telefonie. Bilans można wysłać grupie jako tekst.

## Uruchomienie

Potrzebny jest Mac z Xcode 16 lub nowszym. Aplikacja działa na iOS 17 i nowszych.

1. Otwórz `MTravel.xcodeproj`.
2. Wybierz symulator iPhone'a i naciśnij ⌘R. Testy uruchamia ⌘U.
3. Na własnym telefonie: w ustawieniach targetu MTravel, w zakładce Signing & Capabilities, wybierz swój Team.
