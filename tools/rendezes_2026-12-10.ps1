# my-hungary-car mappa rendezése (2026-12-10). Semmit nem töröl: ami már az új helyen van (átírt változat),
# annak régi példánya az archive/eredeti_rendezes_elott/ mappába kerül.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
if (-not (Test-Path "project.godot")) { throw "Nem a projekt gyökerében vagyok: $root" }
$backup = "archive\eredeti_rendezes_elott"
function Move-ProjectFile($from, $to) {
  if (-not (Test-Path -LiteralPath $from)) { Write-Host "nincs meg (kihagyva): $from"; return }
  if (Test-Path -LiteralPath $to) { $to = Join-Path $backup $from }
  $dir = Split-Path -Parent $to
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  Move-Item -LiteralPath $from -Destination $to
  Write-Host "$from -> $to"
}
Move-ProjectFile "auto_0.png" "archive\regi_auto_kepek\auto_0.png"
Move-ProjectFile "auto_0.png.import" "archive\regi_auto_kepek\auto_0.png.import"
Move-ProjectFile "auto_1.png" "archive\regi_auto_kepek\auto_1.png"
Move-ProjectFile "auto_1.png.import" "archive\regi_auto_kepek\auto_1.png.import"
Move-ProjectFile "auto_10.png" "archive\regi_auto_kepek\auto_10.png"
Move-ProjectFile "auto_10.png.import" "archive\regi_auto_kepek\auto_10.png.import"
Move-ProjectFile "auto_11.png" "archive\regi_auto_kepek\auto_11.png"
Move-ProjectFile "auto_11.png.import" "archive\regi_auto_kepek\auto_11.png.import"
Move-ProjectFile "auto_12.png" "archive\regi_auto_kepek\auto_12.png"
Move-ProjectFile "auto_12.png.import" "archive\regi_auto_kepek\auto_12.png.import"
Move-ProjectFile "auto_13.png" "archive\regi_auto_kepek\auto_13.png"
Move-ProjectFile "auto_13.png.import" "archive\regi_auto_kepek\auto_13.png.import"
Move-ProjectFile "auto_14.png" "archive\regi_auto_kepek\auto_14.png"
Move-ProjectFile "auto_14.png.import" "archive\regi_auto_kepek\auto_14.png.import"
Move-ProjectFile "auto_15.png" "archive\regi_auto_kepek\auto_15.png"
Move-ProjectFile "auto_15.png.import" "archive\regi_auto_kepek\auto_15.png.import"
Move-ProjectFile "auto_16.png" "archive\regi_auto_kepek\auto_16.png"
Move-ProjectFile "auto_16.png.import" "archive\regi_auto_kepek\auto_16.png.import"
Move-ProjectFile "auto_17.png" "archive\regi_auto_kepek\auto_17.png"
Move-ProjectFile "auto_17.png.import" "archive\regi_auto_kepek\auto_17.png.import"
Move-ProjectFile "auto_18.png" "archive\regi_auto_kepek\auto_18.png"
Move-ProjectFile "auto_18.png.import" "archive\regi_auto_kepek\auto_18.png.import"
Move-ProjectFile "auto_19.png" "archive\regi_auto_kepek\auto_19.png"
Move-ProjectFile "auto_19.png.import" "archive\regi_auto_kepek\auto_19.png.import"
Move-ProjectFile "auto_2.png" "archive\regi_auto_kepek\auto_2.png"
Move-ProjectFile "auto_2.png.import" "archive\regi_auto_kepek\auto_2.png.import"
Move-ProjectFile "auto_3.png" "archive\regi_auto_kepek\auto_3.png"
Move-ProjectFile "auto_3.png.import" "archive\regi_auto_kepek\auto_3.png.import"
Move-ProjectFile "auto_4.png" "archive\regi_auto_kepek\auto_4.png"
Move-ProjectFile "auto_4.png.import" "archive\regi_auto_kepek\auto_4.png.import"
Move-ProjectFile "auto_5.png" "archive\regi_auto_kepek\auto_5.png"
Move-ProjectFile "auto_5.png.import" "archive\regi_auto_kepek\auto_5.png.import"
Move-ProjectFile "auto_6.png" "archive\regi_auto_kepek\auto_6.png"
Move-ProjectFile "auto_6.png.import" "archive\regi_auto_kepek\auto_6.png.import"
Move-ProjectFile "auto_7.png" "archive\regi_auto_kepek\auto_7.png"
Move-ProjectFile "auto_7.png.import" "archive\regi_auto_kepek\auto_7.png.import"
Move-ProjectFile "auto_8.png" "archive\regi_auto_kepek\auto_8.png"
Move-ProjectFile "auto_8.png.import" "archive\regi_auto_kepek\auto_8.png.import"
Move-ProjectFile "auto_9.png" "archive\regi_auto_kepek\auto_9.png"
Move-ProjectFile "auto_9.png.import" "archive\regi_auto_kepek\auto_9.png.import"
Move-ProjectFile "auto_v5_00_geometro_Ok.png" "models\auto\auto_v5_00_geometro_Ok.png"
Move-ProjectFile "auto_v5_00_geometro_Ok.png.import" "models\auto\auto_v5_00_geometro_Ok.png.import"
Move-ProjectFile "auto_v5_01_geometro_Ok.png" "models\auto\auto_v5_01_geometro_Ok.png"
Move-ProjectFile "auto_v5_01_geometro_Ok.png.import" "models\auto\auto_v5_01_geometro_Ok.png.import"
Move-ProjectFile "auto_v5_02_muszerfal_muanyag.png" "models\auto\auto_v5_02_muszerfal_muanyag.png"
Move-ProjectFile "auto_v5_02_muszerfal_muanyag.png.import" "models\auto\auto_v5_02_muszerfal_muanyag.png.import"
Move-ProjectFile "auto_v5_03_szovet_ajto.png" "models\auto\auto_v5_03_szovet_ajto.png"
Move-ProjectFile "auto_v5_03_szovet_ajto.png.import" "models\auto\auto_v5_03_szovet_ajto.png.import"
Move-ProjectFile "auto_v5_04_muszerfal_sotet.png" "models\auto\auto_v5_04_muszerfal_sotet.png"
Move-ProjectFile "auto_v5_04_muszerfal_sotet.png.import" "models\auto\auto_v5_04_muszerfal_sotet.png.import"
Move-ProjectFile "auto_v5_05_szellozo.png" "models\auto\auto_v5_05_szellozo.png"
Move-ProjectFile "auto_v5_05_szellozo.png.import" "models\auto\auto_v5_05_szellozo.png.import"
Move-ProjectFile "auto_v5_06_futes_panel.png" "models\auto\auto_v5_06_futes_panel.png"
Move-ProjectFile "auto_v5_06_futes_panel.png.import" "models\auto\auto_v5_06_futes_panel.png.import"
Move-ProjectFile "auto_v5_07_radio.png" "models\auto\auto_v5_07_radio.png"
Move-ProjectFile "auto_v5_07_radio.png.import" "models\auto\auto_v5_07_radio.png.import"
Move-ProjectFile "auto_v5_08_muszeregyseg.png" "models\auto\auto_v5_08_muszeregyseg.png"
Move-ProjectFile "auto_v5_08_muszeregyseg.png.import" "models\auto\auto_v5_08_muszeregyseg.png.import"
Move-ProjectFile "auto_v5_09_szonyeg.png" "models\auto\auto_v5_09_szonyeg.png"
Move-ProjectFile "auto_v5_09_szonyeg.png.import" "models\auto\auto_v5_09_szonyeg.png.import"
Move-ProjectFile "auto_v5_10_hangszoro.png" "models\auto\auto_v5_10_hangszoro.png"
Move-ProjectFile "auto_v5_10_hangszoro.png.import" "models\auto\auto_v5_10_hangszoro.png.import"
Move-ProjectFile "auto_v5_11_rendszam_elso_mat.png" "models\auto\auto_v5_11_rendszam_elso_mat.png"
Move-ProjectFile "auto_v5_11_rendszam_elso_mat.png.import" "models\auto\auto_v5_11_rendszam_elso_mat.png.import"
Move-ProjectFile "auto_v5_12_rendszam_hatso_mat.png" "models\auto\auto_v5_12_rendszam_hatso_mat.png"
Move-ProjectFile "auto_v5_12_rendszam_hatso_mat.png.import" "models\auto\auto_v5_12_rendszam_hatso_mat.png.import"
Move-ProjectFile "auto_v5_13_emblema_krom.png" "models\auto\auto_v5_13_emblema_krom.png"
Move-ProjectFile "auto_v5_13_emblema_krom.png.import" "models\auto\auto_v5_13_emblema_krom.png.import"
Move-ProjectFile "auto_v5_14_felirat_suzuki.png" "models\auto\auto_v5_14_felirat_suzuki.png"
Move-ProjectFile "auto_v5_14_felirat_suzuki.png.import" "models\auto\auto_v5_14_felirat_suzuki.png.import"
Move-ProjectFile "auto_v5_15_felirat_swift.png" "models\auto\auto_v5_15_felirat_swift.png"
Move-ProjectFile "auto_v5_15_felirat_swift.png.import" "models\auto\auto_v5_15_felirat_swift.png.import"
Move-ProjectFile "auto.glb" "models\auto\auto.glb"
Move-ProjectFile "auto.glb.import" "models\auto\auto.glb.import"
Move-ProjectFile "car_part.gd" "scripts\car_part.gd"
Move-ProjectFile "car_part.gd.uid" "scripts\car_part.gd.uid"
Move-ProjectFile "car_slot.gd" "scripts\car_slot.gd"
Move-ProjectFile "car_slot.gd.uid" "scripts\car_slot.gd.uid"
Move-ProjectFile "door.gd" "scripts\door.gd"
Move-ProjectFile "door.gd.uid" "scripts\door.gd.uid"
Move-ProjectFile "files.zip" "archive\files.zip"
Move-ProjectFile "HANG_TELEPITES.txt" "docs\HANG_TELEPITES.txt"
Move-ProjectFile "KREDITEK.txt" "docs\KREDITEK.txt"
Move-ProjectFile "main.gd" "scripts\main.gd"
Move-ProjectFile "main.gd.uid" "scripts\main.gd.uid"
Move-ProjectFile "player.gd" "scripts\player.gd"
Move-ProjectFile "player.gd.uid" "scripts\player.gd.uid"
Move-ProjectFile "swift_0.png" "models\swift\swift_0.png"
Move-ProjectFile "swift_0.png.import" "models\swift\swift_0.png.import"
Move-ProjectFile "swift_1.png" "models\swift\swift_1.png"
Move-ProjectFile "swift_1.png.import" "models\swift\swift_1.png.import"
Move-ProjectFile "swift_10.png" "models\swift\swift_10.png"
Move-ProjectFile "swift_10.png.import" "models\swift\swift_10.png.import"
Move-ProjectFile "swift_11.png" "models\swift\swift_11.png"
Move-ProjectFile "swift_11.png.import" "models\swift\swift_11.png.import"
Move-ProjectFile "swift_12.png" "models\swift\swift_12.png"
Move-ProjectFile "swift_12.png.import" "models\swift\swift_12.png.import"
Move-ProjectFile "swift_13.png" "models\swift\swift_13.png"
Move-ProjectFile "swift_13.png.import" "models\swift\swift_13.png.import"
Move-ProjectFile "swift_14.png" "models\swift\swift_14.png"
Move-ProjectFile "swift_14.png.import" "models\swift\swift_14.png.import"
Move-ProjectFile "swift_15.png" "models\swift\swift_15.png"
Move-ProjectFile "swift_15.png.import" "models\swift\swift_15.png.import"
Move-ProjectFile "swift_16.png" "models\swift\swift_16.png"
Move-ProjectFile "swift_16.png.import" "models\swift\swift_16.png.import"
Move-ProjectFile "swift_17.png" "models\swift\swift_17.png"
Move-ProjectFile "swift_17.png.import" "models\swift\swift_17.png.import"
Move-ProjectFile "swift_2.png" "models\swift\swift_2.png"
Move-ProjectFile "swift_2.png.import" "models\swift\swift_2.png.import"
Move-ProjectFile "swift_3.png" "models\swift\swift_3.png"
Move-ProjectFile "swift_3.png.import" "models\swift\swift_3.png.import"
Move-ProjectFile "swift_4.png" "models\swift\swift_4.png"
Move-ProjectFile "swift_4.png.import" "models\swift\swift_4.png.import"
Move-ProjectFile "swift_5.png" "models\swift\swift_5.png"
Move-ProjectFile "swift_5.png.import" "models\swift\swift_5.png.import"
Move-ProjectFile "swift_6.png" "models\swift\swift_6.png"
Move-ProjectFile "swift_6.png.import" "models\swift\swift_6.png.import"
Move-ProjectFile "swift_7.png" "models\swift\swift_7.png"
Move-ProjectFile "swift_7.png.import" "models\swift\swift_7.png.import"
Move-ProjectFile "swift_8.png" "models\swift\swift_8.png"
Move-ProjectFile "swift_8.png.import" "models\swift\swift_8.png.import"
Move-ProjectFile "swift_9.png" "models\swift\swift_9.png"
Move-ProjectFile "swift_9.png.import" "models\swift\swift_9.png.import"
Move-ProjectFile "swift_elol.png" "docs\referencia_fotok\swift_elol.png"
Move-ProjectFile "swift_elol.png.import" "docs\referencia_fotok\swift_elol.png.import"
Move-ProjectFile "swift_hatul.png" "docs\referencia_fotok\swift_hatul.png"
Move-ProjectFile "swift_hatul.png.import" "docs\referencia_fotok\swift_hatul.png.import"
Move-ProjectFile "swift_motorter.png" "docs\referencia_fotok\swift_motorter.png"
Move-ProjectFile "swift_motorter.png.import" "docs\referencia_fotok\swift_motorter.png.import"
Move-ProjectFile "swift_utaster.png" "docs\referencia_fotok\swift_utaster.png"
Move-ProjectFile "swift_utaster.png.import" "docs\referencia_fotok\swift_utaster.png.import"
Move-ProjectFile "swift.glb" "models\swift\swift.glb"
Move-ProjectFile "swift.glb.import" "models\swift\swift.glb.import"
Move-ProjectFile "vehicle.gd" "scripts\vehicle.gd"
Move-ProjectFile "vehicle.gd.uid" "scripts\vehicle.gd.uid"
Move-ProjectFile "eszkozok\.gdignore" "tools\.gdignore"
Move-ProjectFile "eszkozok\interior.py" "tools\interior.py"
Move-ProjectFile "eszkozok\swift_generator.py" "tools\swift_generator.py"
if ((Test-Path "eszkozok") -and -not (Get-ChildItem -Force "eszkozok")) { Remove-Item "eszkozok" }  # csak az üres mappát
Write-Host "KESZ"
