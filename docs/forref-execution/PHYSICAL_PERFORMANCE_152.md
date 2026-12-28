# FORREF 1.0.152 — Analiza performanței fizice

**Candidat pentru testare. LOCAL GATE REQUIRED. Acceptanța integrală rămâne deschisă.**

FWatch furnizează observațiile. FMobile le citește offline, calculează indicatorii descriptivi și păstrează separat evaluările adăugate de arbitru. Nu sunt introduse comenzi noi pentru arbitrajul live. Jurnalul sportiv rămâne separat de atașamentul de senzori. Interpretările și notele nu creează evenimente de meci.

## Acces în FMobile

- TRAIN → detaliile unei sesiuni încheiate → pictograma cu puls.
- OFFICIATE → detaliile meciului înregistrat → secțiunea fizică → butonul cu puls. Încălzirea asociată se deschide din lista fazelor.
- Performanță → pictograma cu puls → Evoluție fizică. Filtrele de perioadă, mod și protocol pot fi combinate. Tabelele late se derulează orizontal.
- Pe grafic, atingerea sau glisarea selectează observația apropiată. Săgețile parcurg datele. Contorul deschide lista. În Calitatea datelor se pot inspecta întreruperile separat pentru puls și deplasare.

## Blocaje și limite de acceptanță

1. Istoricul complet de la senzor până la telefon rămâne de demonstrat pe dispozitiv în ambele moduri, inclusiv în sleep, la schimbarea fazelor, la reluare, după întreruperea legăturii și la volum maxim. Transferul TRAIN folosește un mesaj mai mare. OFFICIATE fragmentează atașamentele mari. Memoria, energia, timpul de scriere și limitele legăturii reale sunt necunoscute. Un test local al transportului nu închide acest blocaj.
2. Distanța și viteza sunt bazate pe deplasări GNSS acceptate. Filtrul de 4 m și eliminarea salturilor limitează staționarea, mersul lent și vârfurile scurte. Zonele reprezintă timpul acoperit. O perioadă de repaus fără intervale valide rămâne necunoscută. Nu se poate confirma distribuția completă a vitezei pentru astfel de sesiuni.
3. Identificarea independentă a producătorului și precizia numerică nu sunt garantate de API. Confirmarea măsurătorilor de puls și mișcare cere comparație pe teren. În pauza meciului se poate primi puls, dar lipsește seria de mișcare. Dacă se cere viteză în fiecare pauză, rezultatul rămâne incomplet.
4. Datele istorice fără serii detaliate nu pot fi reconstituite. Contextele și rezultatele testelor externe necesită verificare umană. Rezultatele din protocoale cu aceeași etichetă nu devin automat echivalente.
5. Capacități condiționale indisponibile în această integrare sunt accelerația și decelerația valide, coordonatele de meci și înregistrarea după fluierul final. Nicio valoare sintetică nu le înlocuiește.

## Definiții FORREF-PPI/1

- Timpul fizic curge de la start până la sfârșit, inclusiv pauzele. Pentru meci sunt folosite primul start și ultima încheiere a perioadei. Timpul sportiv provine din perioadele raportate de ceas. Un interval între jocul regulamentar și prelungiri este tratat ca pauză. Încălzirea asociată are propria durată. Ferestrele de 15 minute utilizează timpul de joc cu opririle mapate în timp fizic. AT înseamnă timp adițional și ET înseamnă prelungiri.
- Marcajele sunt în milisecunde relative la origine. Ele indică momentul recepției citirii. O observație de puls între 30 și 230 bpm reprezintă intervalul până la următoarea citire doar pentru o separație pozitivă de cel mult 5 s fără oprire. Media este suma produselor bpm × durată împărțită la durata admisă. Nu se extrapolează după ultima citire. Minimul și maximul sunt valori observate. Rezumatul original al ceasului, când există, are medie pe eșantioane și se afișează separat.
- Ultima evaluare datată cel târziu în ziua sesiunii este folosită integral. Pentru aceeași dată prevalează ultima înregistrare locală. O evaluare antedatată poate schimba referința aplicabilă. Numai FCmax declarată măsurată, între 100 și 230 bpm și cel puțin egală cu maximul observat permite procente relative. Acesta este un filtru de compatibilitate tehnică. Actualitatea și metoda determinării FCmax trebuie verificate. Limitele inferioare sunt 0, 50, 60, 70, 80 și 90% din FCmax.
- Distanța este suma intervalelor admise, cu precizie de stocare de 1 cm. Viteza pe interval în km/h este 3,6 × metri / secunde. Media și m/min folosesc durata cumulată a intervalelor GNSS admise. Se exclud opririle și intervalele care trec peste limitele segmentului. De aceea suma segmentelor poate diferi de total. Sunt admise intervale între 1 și 15 s și până la 12 m/s. Rezoluția de stocare nu garantează precizia fizică.
- Limitele inferioare de viteză în km/h sunt 0, 1, 7, 12, 15, 19,8 și 25,2. Limita inferioară este inclusă și cea superioară exclusă. Zonele sunt descriptive și versionate. Timpul pe zonă este raportat la durata validă a semnalului, iar distanța la distanța totală admisă. Un numitor nul produce valoare indisponibilă.
- Efort intens înseamnă cel puțin 15 km/h pe minimum 2 s consecutive, cu intervale GNSS de cel mult 3 s. Sprinturile folosesc același criteriu de continuitate la cel puțin 25,2 km/h. Un sprint poate face parte dintr-un efort intens. Metrii într-o zonă contează și dacă durata nu califică un efort. Pauza între eforturi se măsoară de la finalul unuia la startul următorului numai dacă există continuitate. Frecvența este pe oră de intervale admise de cel mult 3 s în sesiuni cu ferestre eligibile.
- HRR necesită o etapă de efort încheiată adiacentă recuperării. Se folosește ultima citire din cele 2 s anterioare limitei, inclusiv limita, apoi prima la sau în cele 2 s de după 30, 60 și 120 s. Reducerea este FC la final minus FC la reper. Lipsa unui termen, oprirea sau reluarea înainte de reper invalidează diferența. Contextul declarat pe interval are prioritate asupra celui general. O întrerupere declarată exclude HRR pentru acel interval. Recuperarea din meci este necontrolată.
- RPE global, respirator și muscular au scară 0–10, de la efort absent la maxim. Încărcarea în AU este RPE global × durata fizică totală în minute, inclusiv pauzele. Câmpul gol rămâne necunoscut. Valorile sunt datate la salvare în SQLite local, separat de datele sportive. Nu se sincronizează către alt telefon.
- Acoperirea este timpul valid împărțit la durata ferestrei, inclusiv pauzele. Rezoluția raportată este mediana duratelor acceptate. Golurile pot proveni din opriri, filtrare, lipsa unui semnal, limite de stocare sau programarea OS. Graficul nu stabilește cauza. O observație izolată nu stabilește o tendință.
- Săptămânile încep luni. Gruparea separă modul, identificatorul de dispozitiv și generația datelor. Sursele necunoscute sunt izolate pe sesiune. Două unități de același model nu se disting dacă Zepp trimite același identificator. Verifică referințele, protocolul, prescripția, acoperirea și condițiile fiecărei sesiuni înainte de interpretare.

## Limite tehnice și confidențialitate

TRAIN păstrează până la 46.000 de caractere pentru puls, de regulă 4 per observație și 11 la intervale mari. Repetițiile aceleiași valori sub 900 ms sunt suprimate. În fundal sunt cel mult 120 citiri de puls și 30 poziții pe minut când sistemul livrează evenimente. Traseul pentru hartă poate fi compactat la 1.200 de puncte. OFFICIATE păstrează până la 11.500 de citiri de puls și agregate pe perioade, fără coordonate. Ambele moduri pot reține până la 11.000 de intervale de mișcare. Depășirea capacității seriei este semnalată. Fișierele pot pierde observații încă nescrise la închiderea bruscă. Atașamentul de meci are cel mult 24 de fragmente de câte 10.000 de caractere pentru conținutul mare. O retransmitere reîncepe cu fragmentul 0. Confirmarea intermediară nu permite ștergerea.

Datele TRAIN vechi pot oferi doar schimbări de puls și deplasări derivate din coordonate rotunjite sau compactate. Pentru meciurile vechi pot exista doar agregate pe minut. Nicio medie nu este convertită în observații fictive. Datele locale ale utilizatorului trebuie păstrate la actualizare.

Nu există inferențe despre arbitrajul corect din traseu, validarea capacității maxime de sprint din joc, diagnostic, scor general sau estimare a HRV din bpm. Diferența între reprize nu stabilește oboseala.

## Verificare funcțională

- Flutter. Testele din physical_152_test.dart acoperă ponderarea temporală, zonele, eforturile, recuperarea trunchiată, contextul pe interval după redeschidere, FCmax, RPE, protocoalele, cronologia și filtrele pe istoricul stocat. În exemplul de 3 minute, RPE 6 produce 18 AU. Un RPE explicit zero produce zero. O evaluare absentă produce valoare indisponibilă.
- Transport local. Testele din watch_match_document_delivery_test.dart verifică un TRAIN sintetic de 3 ore cu câte 10.800 de valori de puls și intervale de mișcare. Cazul OFFICIATE are patru perioade, două opriri, 10.260 citiri de puls și 9.060 intervale de mișcare. Testul trimite 20 de fragmente, respinge ordinea greșită, verifică absența atașamentului înainte de final și repetă transferul. Coruperea ulterioară a atașamentului nu ascunde evenimentele sportive.
- Zepp. Testele din match_activity.test.js, training_sleep.test.js și training_pages.test.js verifică inclusiv redeschiderea fișierului fizic, limitele, lipsa GPS, două intervale cu pagina ascunsă și citirile după final. Compilarea Zeus pentru Amazfit Bip 6 și verificarea arhivei au trecut. Este inclusă și corecția locală anterioară de compatibilitate QJSC la oprirea serviciului TRAIN.
- Dovezile grafice din pachet provin din widgeturile Flutter cu date de test. OFFICIATE utilizează tema închisă în română. TRAIN utilizează tema deschisă în engleză. Aceste date nu sunt încărcate de aplicația utilizatorului.
- Verificări suplimentare de interoperabilitate pe intrări sintetice, executate separat de suite. Codul JavaScript TRAIN a produs o execuție de 3 ore cu un gol de 20 s. Validatorul Dart a acceptat 10.780 de citiri de puls și 10.780 de intervale de mișcare și a păstrat golul. În cazul OFFICIATE de 2 × 45 și 2 × 15 minute, oprirea simulată la fragmentul 3 din 16 nu a produs confirmare pe ceas. După reluare, conținutul reasamblat a coincis cu cel original. Cititorul Dart a recuperat 8.220 de citiri de puls, dintre care 7.200 în joc, și 7.200 de intervale de mișcare. Testele au folosit transport simulat, fără Bluetooth.
- Verificare finală prin ./tool/verify_cloud.sh cu analiză statică și toate suitele trecute. 441 teste Match Core, 130 persistență și 278 FMobile. Separat, 710 teste Node FWatch au trecut. Aceste totaluri includ testele de regresie existente.

## Matrice de capabilități

PASS indică funcționarea verificată în software pentru intrări admise. Unele rânduri sunt acoperite împreună în același flux sau prin verificarea afișării. PARTIAL indică limite explicite. UNSUPPORTED marchează o capacitate indisponibilă în integrarea curentă. UNVERIFIED păstrează deschisă o validare pe dispozitiv ori științifică. FAIL marchează un rezultat obligatoriu absent. O liniuță în coloana unui mod indică o cerință care nu i se aplică sau nu are date, conform limitării din rând. Un PASS de calcul nu certifică senzorul care furnizează datele.

219 rânduri de evaluare. 166 PASS · 35 PARTIAL · 12 UNSUPPORTED · 6 UNVERIFIED · 0 FAIL. Numărul de rânduri nu este un procent de acceptare.

| Parameter | TRAIN | OFFICIATE | FMobile presentation | Validation status | Limitations |
| --- | --- | --- | --- | --- | --- |
| Timp · ID sesiune | Da | Da | Analiză fizică și cursor | PASS | Necesită limite temporale valide. Data planificată nu devine oră de start. |
| Timp · Tip TRAIN sau OFFICIATE | Da | Da | Analiză fizică și cursor | PASS | Necesită limite temporale valide. Data planificată nu devine oră de start. |
| Timp · Data și ora de start | Da | Da | Analiză fizică și cursor | PASS | Necesită limite temporale valide. Data planificată nu devine oră de start. |
| Timp · Durată fizică totală | Da | Da | Analiză fizică și cursor | PASS | Necesită limite temporale valide. Data planificată nu devine oră de start. |
| Timp · Timp scurs la observație | Da | Da | Analiză fizică și cursor | PASS | Necesită limite temporale valide. Data planificată nu devine oră de start. |
| Timp · Durată activă | Execuție | Cronometru meci | Rezumat și etape | PASS | — |
| Timp · Separare timp fizic și timp sportiv | Execuție | Cronometru meci | Rezumat și etape | PASS | — |
| Timp · Durată recuperare identificabilă | Etape recovery | Intervale între reprize | Rezumat și HRR | PASS | Durata calendaristică a intervalelor, inclusiv întreruperile semnalate. |
| Serii · Puls disponibil în bpm cu marcă temporală | Citiri Zepp | Citiri Zepp | Grafic, cursor și listă | PARTIAL | 30–230 bpm. Timp la recepție. Memorie limitată, continuitate în sleep necertificată. |
| Puls · Medie ponderată în timp | Da | Da | Rezumat și segmente | PASS | Extreme pe observații. Media cere acoperire temporală pozitivă. |
| Puls · Maxim observat valid | Da | Da | Rezumat și segmente | PASS | Extreme pe observații. Media cere acoperire temporală pozitivă. |
| Puls · Minim observat valid | Da | Da | Rezumat și segmente | PASS | Extreme pe observații. Media cere acoperire temporală pozitivă. |
| Puls · FCmax măsurată | Da | Da | Referință aplicată și istoric | PASS | Originea este declarată de utilizator. |
| Puls · FCmax estimată | Da | Da | Referință aplicată și istoric | PASS | Originea este declarată de utilizator. |
| Puls · FCmax necunoscută | Da | Da | Referință aplicată și istoric | PASS | Originea este declarată de utilizator. |
| Puls · FCmax incompatibilă | Da | Da | Referință aplicată și istoric | PASS | Originea este declarată de utilizator. |
| Puls · Separare FCmax și maxim observat | Da | Da | Referință aplicată și istoric | PASS | Originea este declarată de utilizator. |
| Puls · Medie relativă în % FCmax | Da | Da | Zone puls | PASS | Numai cu FCmax măsurată compatibilă. Nu reprezintă praguri metabolice individuale. |
| Puls · Limite individuale în bpm | Da | Da | Zone puls | PASS | Numai cu FCmax măsurată compatibilă. Nu reprezintă praguri metabolice individuale. |
| Puls · Secunde pe zonă | Da | Da | Zone puls | PASS | Numai cu FCmax măsurată compatibilă. Nu reprezintă praguri metabolice individuale. |
| Puls · Procent din timpul cardiac valid pe zonă | Da | Da | Zone puls | PASS | Numai cu FCmax măsurată compatibilă. Nu reprezintă praguri metabolice individuale. |
| Serii · Viteză în km/h cu marcă temporală | Citiri Zepp | Citiri Zepp | Grafic, cursor și listă | PARTIAL | Derivate din intervalele GNSS admise. Viteza este o medie pe interval. Golurile rămân vizibile. |
| Serii · Distanță cumulată în metri cu marcă temporală | Citiri Zepp | Citiri Zepp | Grafic, cursor și listă | PARTIAL | Derivate din intervalele GNSS admise. Viteza este o medie pe interval. Golurile rămân vizibile. |
| Mișcare · Distanță totală observată | Da | Da | Rezumat și segmente | PASS | Pentru distanța și durata GPS admise. Vârful nu este viteza maximă instantanee. |
| Mișcare · Viteză medie | Da | Da | Rezumat și segmente | PASS | Pentru distanța și durata GPS admise. Vârful nu este viteza maximă instantanee. |
| Mișcare · Numitorul mediei | Da | Da | Rezumat și segmente | PASS | Pentru distanța și durata GPS admise. Vârful nu este viteza maximă instantanee. |
| Mișcare · Vârf de viteză observat | Da | Da | Rezumat și segmente | PASS | Pentru distanța și durata GPS admise. Vârful nu este viteza maximă instantanee. |
| Mișcare · Distanță relativă în m/min | Da | Da | Rezumat și segmente | PASS | Pentru distanța și durata GPS admise. Vârful nu este viteza maximă instantanee. |
| Mișcare · Secunde pe zonă | Da | Da | Zone de viteză | PASS | Procente doar pentru un numitor valid și pozitiv. |
| Mișcare · Metri pe zonă | Da | Da | Zone de viteză | PASS | Procente doar pentru un numitor valid și pozitiv. |
| Mișcare · % timp pe zonă | Da | Da | Zone de viteză | PASS | Procente doar pentru un numitor valid și pozitiv. |
| Mișcare · % distanță pe zonă | Da | Da | Zone de viteză | PASS | Procente doar pentru un numitor valid și pozitiv. |
| Zone · Staționare [0, 1) km/h | Clasificare | Clasificare | Zone de viteză | PARTIAL | Filtrul de 4 m poate omite perioade lente. Lipsa citirilor nu măsoară repausul. |
| Zone · Mers [1, 7) km/h | Clasificare | Clasificare | Zone de viteză | PARTIAL | Filtrul de 4 m poate omite perioade lente. Lipsa citirilor nu măsoară repausul. |
| Zone · Alergare ușoară [7, 12) km/h | Da | Da | Zone de viteză | PASS | Convenții descriptive FORREF-PPI/1, fără validare universală. |
| Zone · Moderată [12, 15) km/h | Da | Da | Zone de viteză | PASS | Convenții descriptive FORREF-PPI/1, fără validare universală. |
| Zone · HSR [15, 19,8) km/h | Da | Da | Zone de viteză | PASS | Convenții descriptive FORREF-PPI/1, fără validare universală. |
| Zone · VHSR [19,8, 25,2) km/h | Da | Da | Zone de viteză | PASS | Convenții descriptive FORREF-PPI/1, fără validare universală. |
| Zone · Sprint ≥25,2 km/h | Da | Da | Zone de viteză | PASS | Convenții descriptive FORREF-PPI/1, fără validare universală. |
| Accelerație · Serie cu timp în m/s² | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Accelerație · Număr de eforturi | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Accelerație · Vârf de magnitudine | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Accelerație · Distribuție pe intensitate | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Accelerație · Durată și prag de calificare | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Decelerație · Serie cu timp în m/s² | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Decelerație · Număr de eforturi | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Decelerație · Vârf de magnitudine | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Decelerație · Distribuție pe intensitate | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Decelerație · Durată și prag de calificare | Indisponibil | Indisponibil | Calitatea datelor | UNSUPPORTED | Nu există serie suficient de fiabilă pentru derivare. Nu se definesc eforturi artificiale. |
| Poziție · Latitudine și longitudine cu timp | Dacă există | Fără coordonate | Coordonate și traseu TRAIN | PARTIAL | Geometria poate fi compactată. OFFICIATE păstrează deplasarea fără coordonate. |
| Poziție · Traiectorie geografică | Dacă există | Fără coordonate | Coordonate și traseu TRAIN | PARTIAL | Geometria poate fi compactată. OFFICIATE păstrează deplasarea fără coordonate. |
| Poziție · Calitatea poziționării | Acoperire | Sateliți min–max dacă există | Calitate și întreruperi | PARTIAL | Numărul sateliților este un indiciu, nu o eroare în metri. |
| Poziție · Distanță pe segment | Da | Da | Comparație A/B | PASS | Numai intervalele complet incluse în segment. |
| Efort · Metri HSR | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Metri VHSR | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Metri sprint | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Număr de eforturi ≥15 km/h | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Număr de sprinturi | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Start și sfârșit individual | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Durată individuală | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Distanță individuală | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Vârf individual | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Interval între eforturi | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Interval mediu între eforturi intense | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Prag și durată minimă | Da | Da | Rezumat, benzi și lista de eforturi | PASS | Pe ferestre eligibile. Eforturile ≥15 includ sprinturile. Distanțele pe zone sunt exclusive. |
| Efort · Precizia clasificării în teren | De testat | De testat | Surse și calitate | UNVERIFIED | Necesită referință GNSS și intervale de sprint măsurate independent. |
| Recuperare · FC la final de exercițiu | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · FC la 30 s | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · FC la 60 s | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · FC la 120 s | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Scădere la 30 s | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Scădere la 60 s | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Scădere la 120 s | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Durata intervalului | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Evoluție FC | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Identificare interval incomplet | Etape | Pauze cu puls | HRR și grafic pe interval | PASS | Numai la tranziții cunoscute cu observații disponibile. Meciul rămâne necontrolat. |
| Recuperare · Intensitatea mișcării în recuperare | Cu GPS | Indisponibil în pauză | HRR · km/h | PARTIAL | GNSS nu rămâne activ în pauza meciului. |
| Recuperare · Activă | Da | Da | Context general și suprascriere pe interval | PASS | Declarată de arbitru. O întrerupere declarată exclude HRR pentru acel interval. |
| Recuperare · Pasivă | Da | Da | Context general și suprascriere pe interval | PASS | Declarată de arbitru. O întrerupere declarată exclude HRR pentru acel interval. |
| Recuperare · Întreruptă | Da | Da | Context general și suprascriere pe interval | PASS | Declarată de arbitru. O întrerupere declarată exclude HRR pentru acel interval. |
| Recuperare · Necunoscută | Da | Da | Context general și suprascriere pe interval | PASS | Declarată de arbitru. O întrerupere declarată exclude HRR pentru acel interval. |
| Încărcare · RPE global 0–10 | Da | Da | Efort perceput și rezumat | PASS | Introducere locală după sesiune. Un câmp gol nu este zero. |
| Încărcare · Efort respirator 0–10 | Da | Da | Efort perceput și rezumat | PASS | Introducere locală după sesiune. Un câmp gol nu este zero. |
| Încărcare · Efort muscular 0–10 | Da | Da | Efort perceput și rezumat | PASS | Introducere locală după sesiune. Un câmp gol nu este zero. |
| Încărcare · Ora evaluării | Da | Da | Efort perceput și rezumat | PASS | Introducere locală după sesiune. Un câmp gol nu este zero. |
| Încărcare · Încărcare RPE în AU | Da | Da | Efort perceput și rezumat | PASS | Introducere locală după sesiune. Un câmp gol nu este zero. |
| Încărcare · Durata folosită la RPE | Da | Da | Efort perceput și rezumat | PASS | Introducere locală după sesiune. Un câmp gol nu este zero. |
| Profil · Vârstă în ani | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Masă în kg | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Înălțime în cm | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · FC de repaus | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · FCmax individuală | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Viteză maximă individuală | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Rol central sau asistent | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Nivel competițional | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Data evaluării | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Originea parametrilor fiziologici | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Profil · Istoric de referințe | Da | Da | Profil datat pe telefon | PASS | Evaluări complete declarate. Origine separată pentru masă, înălțime, puls de repaus, FCmax și viteză. |
| Context · Obiectiv | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Tip de antrenament | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Nivel competițional | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Rol | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Temperatură °C | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Umiditate relativă % | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Suprafață | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Interior sau exterior | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Oboseală înainte | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Recuperare înainte | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Calitate somn înainte | Opțional | Opțional | Contextul sesiunii | PARTIAL | Declarații opționale retrospective. Nu sunt observații instrumentale înainte de start. |
| Context · Timp de la sesiunea precedentă | Da | Da | Rezumat | PARTIAL | Doar sesiuni cunoscute și nesuprapuse din istoric integral. Încălzirea asociată rămâne separată. |
| OFFICIATE · Încălzire | — | Asociată | Legătură din meci | PARTIAL | Necesită execuție sincronizată și asociată. Nu se dublează ca antrenament în evoluție. |
| OFFICIATE · Durată meci | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Prima repriză cu timp adițional | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · A doua repriză cu timp adițional | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Prima repriză suplimentară | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · A doua repriză suplimentară | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Ferestre de 15 minute H1 | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Ferestre de 15 minute H2 | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Timp adițional AT | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Comparație H1 cu H2 | — | Da | Segmente și comparație A/B | PASS | Derivate din evenimentele ceasului și timpul oficial disponibil. Opririle rămân vizibile. |
| OFFICIATE · Pauza dintre reprize | — | Interval | Segmente și recuperare | PARTIAL | Durata provine din limitele perioadelor. Puls doar dacă este disponibil, fără GNSS în pauză. |
| OFFICIATE · Pauze în prelungiri | — | Interval | Segmente și recuperare | PARTIAL | Durata provine din limitele perioadelor. Puls doar dacă este disponibil, fără GNSS în pauză. |
| OFFICIATE · Recuperare după meci | — | Indisponibil | Mențiune explicită | UNSUPPORTED | Colectarea se încheie cu meciul. Nu există flux de recuperare post-meci. |
| Segmente · Durată | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Distanță | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · m/min | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Puls mediu | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Puls maxim | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Viteză medie | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Viteză maximă | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Distanță HSR | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Distanță sprint | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Număr de eforturi intense | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Completitudine HR și mișcare | Etapă | Perioadă | Detaliu etapă și comparație A/B | PASS | Un segment fără acoperire nu produce statistici de intensitate. |
| Segmente · Accelerații și decelerații | — | — | Calitate | UNSUPPORTED | Aceeași limitare pentru toate perioadele. |
| TRAIN · Sesiune obișnuită sau evaluare | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Protocol extern și versiune | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Data evaluării | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Durată exercițiu | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Etape de lucru | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Etape de recuperare | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Răspuns FC pe etape | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · FC în intervalul evaluat | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Distanță observată | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Viteză medie menținută | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · HRR | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Completitudinea semnalelor | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Filtrare după protocol și versiune | Da | — | Evaluare standardizată și evoluție | PASS | Interval definit de utilizator din timpul fizic. Cerințele externe nu sunt validate automat. |
| TRAIN · Intensitate prescrisă | Manual | — | Evaluare și context | PARTIAL | Informații declarate. Validitatea rezultatului, unitățile și respectarea protocolului necesită verificare externă. |
| TRAIN · Intensitate realizată declarată | Manual | — | Evaluare și context | PARTIAL | Informații declarate. Validitatea rezultatului, unitățile și respectarea protocolului necesită verificare externă. |
| TRAIN · Status protocol | Manual | — | Evaluare și context | PARTIAL | Informații declarate. Validitatea rezultatului, unitățile și respectarea protocolului necesită verificare externă. |
| TRAIN · Condiții de mediu | Manual | — | Evaluare și context | PARTIAL | Informații declarate. Validitatea rezultatului, unitățile și respectarea protocolului necesită verificare externă. |
| TRAIN · Rezultat și validare externă | Manual | — | Evaluare și context | PARTIAL | Informații declarate. Validitatea rezultatului, unitățile și respectarea protocolului necesită verificare externă. |
| Prezentare · Rezumat individual | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Analiză puls | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Linie puls mediu | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Analiză mișcare | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Grafic sincronizat | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Limitele fazelor | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Inspecție punctuală | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Analiză recuperare | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Prezentare · Comparație între segmente | Da | Da | Analiză fizică | PASS | Serii disponibile. Golurile sunt întreruperi ale graficului. |
| Evoluție · 7 zile | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · 28 zile | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · 90 zile | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · Sezon curent | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · Interval personalizat | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · Filtru TRAIN | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · Filtru OFFICIATE | Da | Da | Evoluție fizică | PASS | Sezonul necesită datele configurate. Agregări pe zile locale. |
| Evoluție · Durată totală înregistrată | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Timp activ săptămânal | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Distanță săptămânală | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · HSR săptămânal | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Sprint săptămânal | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Număr meciuri | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Număr antrenamente | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Frecvență eforturi intense | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Distribuție zone FC | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Sarcină RPE pe săptămână | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Istoric RPE | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Istoric FC de repaus | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · Vârfuri de viteză datate | Da | Da | Tabele datate și săptămâni | PASS | Sume pe date cunoscute. Sursele, modurile și versiunile sunt separate. Săptămânile pot fi parțiale. |
| Evoluție · FC la efort submaximal echivalent | Protocol și versiune | — | Comparație evaluări | PARTIAL | Se pot confrunta date, intervale, condiții, prescripții și rezultate. Echivalența și validarea rămân în sarcina specialistului. |
| Evoluție · Viteză la intensitate fiziologică echivalentă | Protocol și versiune | — | Comparație evaluări | PARTIAL | Se pot confrunta date, intervale, condiții, prescripții și rezultate. Echivalența și validarea rămân în sarcina specialistului. |
| Evoluție · HRR în condiții comparabile | Protocol și versiune | — | Comparație evaluări | PARTIAL | Se pot confrunta date, intervale, condiții, prescripții și rezultate. Echivalența și validarea rămân în sarcina specialistului. |
| Evoluție · Menținere intensitate prescrisă | Protocol și versiune | — | Comparație evaluări | PARTIAL | Se pot confrunta date, intervale, condiții, prescripții și rezultate. Echivalența și validarea rămân în sarcina specialistului. |
| Evoluție · Evoluție rezultate validate | Protocol și versiune | — | Comparație evaluări | PARTIAL | Se pot confrunta date, intervale, condiții, prescripții și rezultate. Echivalența și validarea rămân în sarcina specialistului. |
| Evoluție · m/min în meci | — | Da | Tabel cronologic | PASS | Rezultate descriptive. Fără concluzie de oboseală. |
| Evoluție · Distanță HSR în meci | — | Da | Tabel cronologic | PASS | Rezultate descriptive. Fără concluzie de oboseală. |
| Evoluție · Frecvență de eforturi în meci | — | Da | Tabel cronologic | PASS | Rezultate descriptive. Fără concluzie de oboseală. |
| Evoluție · H1 față de H2 | — | Da | Tabel cronologic | PASS | Rezultate descriptive. Fără concluzie de oboseală. |
| Evoluție · Răspuns cardiovascular între meciuri | — | Da | Tabel cronologic | PASS | Rezultate descriptive. Fără concluzie de oboseală. |
| Comparații · Număr de sesiuni | Da | Da | Evoluție și condiții | PASS | Pot fi consultate observațiile individuale. |
| Comparații · Date observații | Da | Da | Evoluție și condiții | PASS | Pot fi consultate observațiile individuale. |
| Comparații · Referințe aplicabile | Da | Da | Evoluție și condiții | PASS | Pot fi consultate observațiile individuale. |
| Comparații · Acoperire și diferențe de context | Da | Da | Evoluție și condiții | PASS | Pot fi consultate observațiile individuale. |
| Comparații · Avertisment pentru observație unică | Da | Da | Evoluție și condiții | PASS | Pot fi consultate observațiile individuale. |
| Comparații · Comparabilitate științifică | De verificat | De verificat | Avertisment și condiții | UNVERIFIED | Niciun grup nu este declarat echivalent automat. |
| Calitate · Producător și model | Da | Da | Sursa dispozitivului | PARTIAL | Marca Amazfit pentru identificatorii recunoscuți. Altfel codul sau numele transmis. Fără identificare OEM garantată. |
| Calitate · Sursa semnalelor | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Număr observații | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Rezoluție temporală observată | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Durată validă | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Durată lipsă | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Procent completitudine | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Lista întreruperilor | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Originea derivărilor | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Versiunea definițiilor | Da | Da | Calitate, zone și formule | PASS | HR și mișcare analizate independent. Distanța și viteza au aceeași acoperire. |
| Calitate · Precizie instrumentală FC | De testat | De testat | Necesită teste fizice | UNVERIFIED | LOCAL GATE REQUIRED. Testele software nu măsoară precizia sau bateria. |
| Calitate · Precizie instrumentală mișcare | De testat | De testat | Necesită teste fizice | UNVERIFIED | LOCAL GATE REQUIRED. Testele software nu măsoară precizia sau bateria. |
| Calitate · Continuitate sleep pe dispozitiv | De testat | De testat | Necesită teste fizice | UNVERIFIED | LOCAL GATE REQUIRED. Testele software nu măsoară precizia sau bateria. |
| Calitate · Transfer Bluetooth complet pe dispozitiv | De testat | De testat | Necesită teste fizice | UNVERIFIED | LOCAL GATE REQUIRED. Testele software nu măsoară precizia sau bateria. |
| Persistență · Recitire după salvare | Da | Da | Stocare și transfer local | PASS | Teste automate și transport local. Fără certificare la întreruperea alimentării. |
| Persistență · Sincronizare repetată fără dublare | Da | Da | Stocare și transfer local | PASS | Teste automate și transport local. Fără certificare la întreruperea alimentării. |
| Persistență · Respingere date invalide | Da | Da | Stocare și transfer local | PASS | Teste automate și transport local. Fără certificare la întreruperea alimentării. |
| Persistență · Jurnal sportiv independent de atașament | Da | Da | Stocare și transfer local | PASS | Teste automate și transport local. Fără certificare la întreruperea alimentării. |
| Protecții · Fără cerință nouă în timpul arbitrajului | Da | Da | Flux de consultare | PASS | Verificare software. Nu se apreciază poziționarea arbitrală. |
| Protecții · Fără scor de fitness sau diagnostic | Da | Da | Flux de consultare | PASS | Verificare software. Nu se apreciază poziționarea arbitrală. |
| Protecții · Fără derivare HRV din bpm | Da | Da | Flux de consultare | PASS | Verificare software. Nu se apreciază poziționarea arbitrală. |
