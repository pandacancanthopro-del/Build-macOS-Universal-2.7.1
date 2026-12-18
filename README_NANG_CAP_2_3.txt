YouTube MultiScreen Pro macOS 2.3 - Monterey Intel

Nguon: 2.2 cua nguoi dung. Giu OfflineLicense, public key va ma may. KHONG dua private key len GitHub.

Chuc nang: phu de TV mac dinh tat; checkbox bat/tat; thanh tien do + thoi luong; preview TV qua player YouTube rieng duoc mute va dong bo gan dung; MP4 dung AVPlayerLayer cung player; them/xoa hieu ung am thanh (mp3/wav/m4a/aiff/aac), luu duong dan qua UserDefaults.

Gioi han: Preview YouTube khong phai mirror pixel-perfect, co the tre, bi chan nhung, hoac khong tai do WebKit/YouTube; viec tao hai player co the nang voi Mac RAM 4 GB. Phu de da in vao video khong tat duoc. Video chan nhung khong the vuot han che.

Tren GitHub: thay Sources/main.swift, Info.plist, build-macos.sh va .github/workflows/build-macos-pkg.yml (neu dung workflow nay). Neu dung main.yml cu, cap nhat version 2.3.0 va path app la build/YouTube MultiScreen Pro.app; nen chi giu 1 workflow chinh de tranh nham. Chay Actions, tai artifact PKG, cai va thu tren Monterey 12.7.6.

Trang thai: da sua ma nguon, CHUA build/kiem thu tren macOS. GitHub Actions moi xac nhan build thanh cong.
