# Gelen asset'ler

İndirdiğin asset'leri buraya bırak, her paket kendi klasöründe olsun:

    _incoming/<paket-adi>/
        (dosyalar: .png, .glb/.fbx/.blend, .wav/.ogg ...)
        LICENSE.txt veya kaynak.txt  -> indirme linki + lisans adı

Bu klasör git'e girmez (repo public). Claude lisansı kontrol eder, uygun olanları
`art/sprites`, `art/environments` vb. altına dönüştürüp taşır ve oyuna bağlar.
Ücretli asset'ler public repoya konmaz: ya repo private yapılır ya da bu klasörde kalır.
