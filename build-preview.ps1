$ErrorActionPreference = 'Stop'
$root = "C:\Users\dwad\Projects\krypciokgate"
$enc = New-Object System.Text.UTF8Encoding($true)
$encNoBom = New-Object System.Text.UTF8Encoding($false)

function ReadU8($p) { return [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8) }
function WriteU8($p, $t) { [IO.File]::WriteAllText($p, $t, $enc) }
function WriteU8Tpl($p, $t) { [IO.File]::WriteAllText($p, $t, $encNoBom) }

$fac = @('Basen','Parking na miejscu','Bezpłatne WiFi','Spa i centrum fitness','Pokoje dla niepalących','Restauracja','Bar','Śniadanie w formie bufetu')
$facHtml = ($fac | ForEach-Object { '<li><svg viewBox="0 0 24 24"><path d="M5 12.5 10 18l9-11" fill="none" stroke="#008009" stroke-width="2.4"/></svg>' + $_ + '</li>' }) -join "`r`n          "
$f1='https://cf.bstatic.com/xdata/images/hotel/max1024x768/589208884.jpg?k=2c061d1db53a5f04c753c5ab8b3c70a1955bd23df9319c37ef1a15599b11f7b3'
$f2='https://cf.bstatic.com/xdata/images/hotel/max1024x768/434764720.jpg?k=d8606880766fbe06b9c095c8b8df5be2e2d1471ddc544d91d87d095deabb7ea6'
$f3='https://cf.bstatic.com/xdata/images/hotel/max1024x768/692084791.jpg?k=425c7a27a637589664f546c02946b43353be75ae9ada9a5c6e0070c422d883fb'
$av='https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=80&h=80&fit=crop'

$t = ReadU8 "$root\template\booking.html"
$t = $t.Replace('TUTAJFACILITIES', $facHtml).Replace('TUTAJGWIAZDKI','★★★★★').Replace('TUTAJOCENA','9,2').Replace('TUTAJOPINIE','1 284')
$t = $t.Replace('TUTAJLOKOCENA','9,7').Replace('TUTAJNAZWA','Warsaw Presidential Hotel').Replace('TUTAJMIASTO','Warszawa')
$t = $t.Replace('TUTAJADRES','Al. Jerozolimskie 65/79, 00-697 Warszawa')
$t = $t.Replace('TUTAJDATAI','2026-12-10').Replace('TUTAJDATAO','2026-12-12')
$t = $t.Replace('TUTAJDATA2','12.12.2026').Replace('TUTAJDATA','10.12.2026')
$t = $t.Replace('TUTAJOPIS','Hotel położony w samym centrum Warszawy, naprzeciwko Dworca Centralnego i 400 m od centrum handlowego Złote Tarasy. Do dyspozycji Gości: pokoje z panoramicznym widokiem na miasto, minibarem i klimatyzacją, trzy restauracje, sky bar na najwyższym piętrze, spa, centrum fitness oraz kasyno. Każdego ranka podawane jest urozmaicone śniadanie w formie bufetu.')
$t = $t.Replace('TUTAJOPINIA_AUTOR','Kamil').Replace('TUTAJOPINIA','„Zacząć dzień wschodem słońca nad Warszawą, a wieczorem drink na tarasie z panoramą miasta — idealnie.”').Replace('TUTAJFLAGA','CZ').Replace('TUTAJAVATAR',$av)
$t = $t.Replace('TUTAJROOM3','Apartament z widokiem').Replace('TUTAJROOM2','Pokój typu Superior').Replace('TUTAJROOM','Pokój typu Deluxe')
$t = $t.Replace('TUTAJCENA3','1870').Replace('TUTAJCENA2','1483').Replace('TUTAJPERNOC','645').Replace('TUTAJCENA','1290')
$t = $t.Replace('TUTAJFOTA5',$f3).Replace('TUTAJFOTA4',$f2).Replace('TUTAJFOTA3',$f1).Replace('TUTAJFOTA2',$f2).Replace('TUTAJFOTA',$f1)
$t = $t.Replace('TUTAJPAYBASE','payment-preview.html')
WriteU8 "$root\booking-preview.html" $t

$p = ReadU8 "$root\template\payment.html"
$p = $p.Replace('TUTAJNAZWA','Warsaw Presidential Hotel').Replace('TUTAJADRES','Al. Jerozolimskie 65/79, 00-697 Warszawa')
WriteU8 "$root\payment-preview.html" $p

$st = ReadU8 "$root\template\payment-status.html"
$st = $st.Replace('TUTAJNAZWA','Warsaw Presidential Hotel')
WriteU8 "$root\payment-status.html" $st

"booking leftover=" + ((([regex]::Matches($t,'TUTAJ[A-Z0-9]+'))|ForEach-Object{$_.Value}|Sort-Object -Unique) -join ',')
"payment leftover=" + ((([regex]::Matches($p,'TUTAJ[A-Z0-9]+'))|ForEach-Object{$_.Value}|Sort-Object -Unique) -join ',')
"status leftover=" + ((([regex]::Matches($st,'TUTAJ[A-Z0-9]+'))|ForEach-Object{$_.Value}|Sort-Object -Unique) -join ',')
