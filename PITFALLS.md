# raphael 绉绘韪╁潙璁板綍

鎸夐亣鍒伴『搴忚锛屾瘡鏉￠兘鏄?*鐜拌薄 鈫?鍘熷洜 鈫?瑙ｆ硶**銆傜粰鍚庢潵鑰咃紙鍜屾湭鏉ョ殑鑷繁锛夌渷鏃堕棿銆?
---

## 涓€銆佹満鍨嬩笌璧勬枡

### 1. 浠ｅ彿鎼為敊锛歸hyred 涓嶆槸 K20 Pro
- **鐜拌薄**锛氭悳 `whyred` 鍑烘潵鐨勫唴鏍告簮鐮佹槸 sdm636 鐨?- **鍘熷洜**锛歚whyred` = 绾㈢背 Note 5 Pro锛堥獊榫?636锛夛紱**K20 Pro / Mi 9T Pro = `raphael`**锛岃嚦灏婄増 = `raphaelin`锛?55+锛?- **瑙ｆ硶**锛氳鍑?`raphael`锛涗笅娓告簮鐮佺敤 [UtsavBalar1231/kernel_xiaomi_raphael](https://github.com/UtsavBalar1231/kernel_xiaomi_raphael)

### 2. 绀惧尯鎴愭灉鑳界渷涓€鍗婂懡
- **鐜拌薄**锛氬噯澶囨墜鍐?500 琛岃澶囨爲
- **瑙ｆ硶**锛歱mOS/Nura 宸叉湁 raphael 涓荤嚎 6.16.9 绉绘锛堝睆骞?瑙︽懜/USB/3D/钃濈墮閮?works锛夛紝鐩存帴鎷夸粬浠殑 dts锛?086 琛岋級+ 鐢ㄤ粬浠獙璇佽繃鐨勯┍鍔ㄧ粍鍚堬紝姣旀墜鍐欏彲闈犲緱澶?- 璧勬簮锛歔SM8150 涓荤嚎鍐呮牳鏍慮(https://gitlab.nura.eco/soc/qualcomm-sm8150/linux)锛堝垎鏀?`sm8150/6.17`锛?
### 3. GitLab 绔欑偣鏈?Anubis 鍙嶇埇
- **鐜拌薄**锛歚raw` 鏂囦欢涓嬭浇杩斿洖 HTML 鎸戞垬椤碉紱`git clone` 鎶?`schannel: CRYPT_E_REVOCATION_OFFLINE`
- **鍘熷洜**锛歯ura.eco 鐢?Anubis 鎸＄埇铏紱Windows git 鐨?schannel 鍚庣鍚婇攢妫€鏌ヨ繛涓嶄笂缃?- **瑙ｆ硶**锛?  ```sh
  git -c http.sslVerify=false clone --depth 1 --filter=blob:none --sparse https://gitlab.nura.eco/...
  git sparse-checkout set arch/arm64/boot/dts/qcom
  ```
  姣旀姄 raw 闈犺氨寰楀

---

## 浜屻€乥oot.img 鏍煎紡

### 4. K20 Pro 鏄?header v1 + 鏈帇缂╁唴鏍?- **鐜拌薄**锛氫笂娓?`android-v2` 鑴氭湰鎷掔粷锛宍android-legacy` 涔熸嫆缁?- **鍘熷洜**锛?  - `android-v2` 鍙啓 header v2
  - `android-legacy` 鍙 **gzip 鍐呮牳**
  - 鑰?raphael 鐨?kernel 鍖烘槸 `"UNCOMPRESSED_IMG"` 鏍囪 + 鏈帇缂?arm64 Image + 杩藉姞 DTB
- **瑙ｆ硶**锛氬啓涓撶敤鎵撳寘鍣?`tools/android-raphael.py`

### 5. 灏忕背 Image 鐨?ARMd magic 涓嶅湪 0x38
- **鐜拌薄**锛氳剼鏈柇瑷€ `image[56:60] == b"ARM\x64"` 澶辫触
- **鍘熷洜**锛氬巶鍟嗗唴鏍稿湪 Image 鍓嶅浜嗕竴娈碉紝magic 鍦?**0x40**锛堝師鍘傚共鍑€鍖呯敋鑷冲湪 **0x4C**锛夛紱涓斾笉鍚岀増鏈亸绉讳笉鍚?- **瑙ｆ硶**锛氭帴鍙?0x38/0x40 涓ょ锛?*鍒緷璧?magic 鍋忕Щ鏉ュ畾浣?*锛屽畠鍙槸瀹屾暣鎬ф鏌?
### 6. 鍘熷巶 boot.img 鐨?ramdisk 鏄?0
- **鐜拌薄**锛氫粠绾垮埛鍖呮姞鐨勫師鍘?`boot.img`锛宍ramdisk_size = 0`
- **鍘熷洜**锛欰ndroid 10 鐨?raphael 鎶?ramdisk 鏀惧湪鍒锛汳agisk 鐗堟墠鍔犱簡 ramdisk
- **瑙ｆ硶**锛氱敤 **Magisk 鐗?*褰撴ā鏉匡紙宸茶瘉鏄?甯?ramdisk 涓旇兘鍚姩"锛?
### 7. ramdisk 鏄湭鍘嬬缉 cpio锛屼笉鏄?gzip
- **鐜拌薄**锛歚gzip.BadGzipFile: Not a gzipped file (b'\x07')`
- **鍘熷洜**锛氬皬绫崇殑 ramdisk 鐩存帴浠?`070701` 寮€澶达紙鏈帇缂?newc cpio锛?- **瑙ｆ硶**锛氬厛鐪嬪墠 6 瀛楄妭锛屾槸 cpio 灏卞師鏍风敤锛屽彧鏈夌湡鏄?gzip 鎵嶈В

### 8. payload 閲屽鑷繁鐨?DTB 浼氳 fdt-handoff 澶辨晥
- **鐜拌薄**锛氬唴鏍歌捣鏉ヤ簡浣嗘病鏈夊唴瀛樻槧灏?/ 鐩存帴鎸?- **鍘熷洜**锛歚ARM64_FDT_HANDOFF` 鍙湪**鏀跺埌鐨勬爲鍖归厤** `/chosen/fdt-handoff` 鏃舵墠鍒囨崲鍒板唴寤烘爲銆傚鎴戜滑鑷繁鐨?DTB锛坈ompatible `xiaomi,raphael`锛夆啋 涓嶅尮閰?鈫?鍐呮牳鎷块偅妫?瑁?鏍戝惎鍔?- **瑙ｆ硶**锛歱ayload 淇濈暀**妯℃澘鍘熸湁鐨勫巶鍟?DTB**锛坄qcom,sm8150-cdp` / `RAPHAEL`锛夛紝璁?handoff 鐢熸晥

### 8b. 鐪熸鑳藉惎鍔ㄧ殑鏍煎紡锛歡zip(Image) + 杩藉姞 DTB锛宧eader v0 猸?- **鐜拌薄**锛氱敤灏忕背妯℃澘锛坔eader v1 + UNCOMPRESSED_IMG锛夋€庝箞閮借捣涓嶆潵锛涚敤 mkbootimg 鐨?v0 涔熻捣涓嶆潵
- **鐪熺浉**锛氭嬁 pmOS 閭ｄ釜**瀹炴祴鑳藉惎鍔?*鐨?boot.img 鎷嗗紑鐪嬶紝瀹冪殑 kernel 鍖烘槸
  ```
  gzip(Image 45.3 MB) + 杩藉姞 DTB (102 KB, compatible "xiaomi,raphael")
  ```
  澶撮儴 `header_version = 0`銆乣kernel_addr = 0x8000`銆佹棤 AVB footer銆?  鍗曠敤 `mkbootimg --kernel Image.gz` 灏戜簡**杩藉姞 DTB**杩欎竴姝ワ紝鍐呮牳鎷夸笉鍒拌澶囨爲銆?- **瑙ｆ硶**锛?  ```sh
  cat Image.gz raphael.dtb > kernel-with-dtb
  mkbootimg --kernel kernel-with-dtb --ramdisk initramfs.cpio.gz \
    --kernel_offset 0x8000 --ramdisk_offset 0x1000000 --tags_offset 0x100 \
    --pagesize 4096 --header_version 0 \
    --cmdline "console=ttyMSM0,115200 earlycon=msm_geni_serial,0xa90000"
  ```
- **楠岃瘉鎶€宸?*锛歚gzip.decompress` 鎶?`Not a gzipped file (b'\xd0\r')` 灏辨槸"gzip 鍚庨潰绱ц窡 FDT"鐨勪俊鍙凤紝鐢?`zlib.decompressobj(31)` 鍙?`unused_data`

### 8c. 鏈€鏈夋晥鐨勪竴姝ワ細鍏堝埛绀惧尯楠岃瘉杩囩殑闀滃儚
- 鎶?[GengWei1997/Nura-raphael-ci](https://github.com/GengWei1997/Nura-raphael-ci) release 閲岀殑 `boot.img`锛?0 MB锛塦fastboot boot` 杩涘幓
- 缁撴灉锛氬睆骞曚寒銆乣Kernel: 7.3.0-raphael`銆佽繘 pmOS debug shell锛?Waiting for root partition"锛?- **涓€涓嬪瓙鎶?纭欢/bootloader/璁惧鏍戞湁娌℃湁闂"鍏ㄩ儴鎺掗櫎**锛屽彧鍓╂墦鍖呮牸寮忚璋?- 杩欎釜浠撳簱杩樻湁 `firmware-xiaomi-raphael`锛?1.8 MB锛學i-Fi/GPU/modem 鍥轰欢锛夊拰瀹屾暣 `phosh.img.gz`

---

## 涓夈€佸唴鏍搁厤缃紙鏈€鑳藉潙浜虹殑鍦版柟锛?
### 9. arm64 娌℃湁 `CONFIG_BUILTIN_DTB`
- **鐜拌薄**锛歚devices/config` 鎶?symbol 琚涪寮?- **鍘熷洜**锛歚BUILTIN_DTB` 鍙瓨鍦ㄤ簬 loongarch/mips/riscv/sh锛?*arm64 鐢?`CONFIG_ARM64_FDT_HANDOFF`**锛堝畠 `select GENERIC_BUILTIN_DTB`锛?- **瑙ｆ硶**锛歚CONFIG_ARM64_FDT_HANDOFF=y` + `CONFIG_BUILTIN_DTB_NAME="qcom/sm8150-xiaomi-raphael"` + dts 閲屽啓 `/chosen/fdt-handoff`

### 10. 52 浣?VA 璁╁唴鏍稿湪 head.S 闈欓粯姝讳骸 猸?鏈€鍧?- **鐜拌薄**锛歚fastboot boot` 杩斿洖 `Booting OKAY`锛岀劧鍚?*涓插彛娌¤緭鍑恒€佸睆骞曟病鍙嶅簲銆乸store 绌虹櫧銆丄BL 鐩存帴鍥?fastboot**
- **鍘熷洜**锛?.3 鐨?arm64 defconfig 榛樿 `ARM64_VA_BITS_52`锛圠inux 6.12+ 鐨勬柊榛樿锛岀粰鏀寔 LVA 鐨勬柊纭欢锛夈€?*SM8150 鐨?Cortex-A76 鏄?48 浣?*锛屽唴鏍稿湪 `head.S` 鏌?`ID_AA64MMFR0` 鍙戠幇涓嶆敮鎸侊紝鐩存帴澶嶄綅鈥斺€旀瘮涓插彛鍒濆鍖栬繕鏃?- **瑙ｆ硶**锛?  ```
  # CONFIG_ARM64_VA_BITS_52 is not set
  CONFIG_ARM64_VA_BITS_48=y
  # CONFIG_ARM64_PA_BITS_52 is not set
  CONFIG_ARM64_PA_BITS_48=y
  ```

### 11. Kconfig 鐨?choice 涓嶈兘"鍔?鍙兘"鎹?
- **鐜拌薄**锛氬彧鍐?`VA_BITS_48=y` 浼氬け璐ワ紝1 鍒嗛挓灏辩孩
- **鍘熷洜**锛歚choice` 鍙兘閫変竴涓€俤efconfig 宸叉湁 `VA_BITS_52=y`锛屽啀鍔?`_48=y` 鈫?涓や釜閮?y 鈫?鏈€缁?48 鍙樻垚 n 鈫?`devices/config` 鐨勬牎楠屽櫒鐩存帴鎶ラ敊
- **瑙ｆ硶**锛?*蹇呴』鍏?`# CONFIG_ARM64_VA_BITS_52 is not set` 鍐嶅紑 48**

### 12. `devices/config` 鏄剼鏈笉鏄?make 鐩爣
- **鐜拌薄**锛歚make devices/config` 鎶?`No rule to make target`
- **瑙ｆ硶**锛歚ARCH=arm64 LLVM=1 sh ./devices/config raphael <objdir>`锛堣鍦ㄥ唴鏍告爲鏍圭洰褰曡窇锛?
### 13. 鐚滅殑 symbol 鍚嶄竴鍗婃槸閿欑殑
- **鐜拌薄**锛歝onfigure 澶辫触锛屼絾鎶ラ敊鍙"鏌愪釜 symbol 琚涪寮?
- **瀹為檯韪╁埌鐨?*锛?  | 鍐欓敊 | 姝ｇ‘ |
  |---|---|
  | `CONFIG_PHY_QCOM_QMP` | `CONFIG_PHY_QCOM_QMP_USB` |
  | `CONFIG_CHARGER_LN8000` | 7.3 鏍规湰娌℃湁杩欎釜椹卞姩 |
  | `CONFIG_BUILTIN_DTB` | `CONFIG_ARM64_FDT_HANDOFF` |
- **瑙ｆ硶**锛氭湰鍦?`git sparse-checkout set '/**/Kconfig'` 鐒跺悗 grep `^config SYMBOL$`锛屽埆鐚?
---

## 鍥涖€乴inux-perpetua 7.3 鐨勭己鍙?
### 14. 缂?GTX8 瑙︽懜椹卞姩
- **鐜拌薄**锛歚CONFIG_TOUCHSCREEN_GOODIX_GTX8` 涓嶅瓨鍦?- **鍘熷洜**锛?.3 鍙湁 `goodix.c` / `goodix_berlin` / `goodix_gt9896`锛屾病鏈?gtx8锛涜€?K20 Pro 鏄?**GT9886**锛圢ormandy 鍗忚锛屽睘 gtx8 绯诲垪锛?- **瑙ｆ硶**锛歚tools/overlay-gtx8.sh` 浠庝富绾?6.17 鎷烽┍鍔?+ 鍔?Kconfig/Makefile 鏉＄洰锛堝箓绛夛級

### 15. `pm8150*.dtsi` 缂?charger / fuel-gauge / RTC / SDAM
- **鐜拌薄**锛歞ts 寮曠敤 `&pm8150b_charger`銆乣&pm8150b_fg`銆乣&pm8150_rtc`銆乣&pm8150_sdam_2` 鍏ㄦ壘涓嶅埌
- **鍘熷洜**锛?.3 鐨?pm8150b.dtsi 鍙湁鍩虹鑺傜偣锛?031 瀛楄妭锛夛紝6.17 鏈夊厖鐢靛拰鐢甸噺璁★紙5227 瀛楄妭锛?- **瑙ｆ硶**锛氱敤 6.17 鐨勮秴闆嗙増鏈鐩栵紙overlay 鏃舵嫹璐濓級

### 16. 娌℃湁 IPA 鑺傜偣
- **鐜拌薄**锛歚&ipa` 寮曠敤鎮┖
- **瑙ｆ硶**锛氫粠 dts 鍒犳帀锛圛PA 鏄綉缁滃姞閫熷櫒锛屼笉褰卞搷鍚姩锛?
---

## 浜斻€佺幆澧冧笌宸ュ叿閾?
### 17. Windows 鏃犵鐞嗗憳 鈫?WSL 瑁呬笉浜?- **鐜拌薄**锛歚wsl --import` 鎶?`WSL_E_CLASSNOTREG`锛岃В鍖呭井杞畼鏂?msixbundle 涔熻窇涓嶈捣鏉ワ紙`Add-AppxPackage` 闇€瑕佹彁鏉冿級
- **瑙ｆ硶**锛?*鎵€鏈夌紪璇戣蛋 GitHub Actions**锛涙湰鍦板彧鍋氭墦鍖咃紙Python 璺ㄥ钩鍙帮級鍜?`fastboot`/`adb`

### 18. 闇€瑕?git 浣嗘病鏈?鈫?MinGit 渚挎惡鐗?- **鐜拌薄**锛氱郴缁熸病鏈?git
- **瑙ｆ硶**锛歚MinGit-2.47.1-64-bit.zip`锛?5 MB锛岃В鍘嬪嵆鐢級锛屼笉鍙戝畨瑁呭寘銆佷笉闇€绠＄悊鍛?
### 19. Magisk 鐨?su 榛樿涓嶇粰 ADB
- **鐜拌薄**锛歚adb shell su -c id` 鎶?`Permission denied`锛屾棩蹇?`su: request rejected (2000)`
- **鍘熷洜**锛歁agisk 璁剧疆閲屻€岃秴绾х敤鎴疯闂€嶉粯璁ゆ槸**浠呭簲鐢?*锛宻hell锛坲id 2000锛夎鍏ㄥ眬鎷掔粷鈥斺€旀墍浠ュ湪"瓒呯骇鐢ㄦ埛"鍒楄〃閲屾牴鏈壘涓嶅埌 shell 杩欎竴鏉?- **瑙ｆ硶**锛歁agisk 鈫?鈿?璁剧疆 鈫?瓒呯骇鐢ㄦ埛 鈫?瓒呯骇鐢ㄦ埛璁块棶 鈫?**銆屽簲鐢ㄥ拰 ADB銆?*

### 20. 蹇呴』鎿?dtbo
- **鐜拌薄**锛氫笉鎿︾殑璇濊澶囨爲琚鐩?- **鍘熷洜**锛歳aphael 鐨?ABL 浼氭妸 `dtbo` 鍒嗗尯鐨?overlay 鍚堝苟鍒板唴鏍歌澶囨爲涓婏紝鎴戜滑鐨勬爲琚皬绫崇殑瑕嗙洊
- **瑙ｆ硶**锛歚fastboot erase dtbo`锛堝浠藉厛鍋氬ソ锛夛紝澶辫触鍚庣敤 `fastboot flash dtbo 澶囦唤.img` 鎭㈠
- **娉ㄦ剰**锛氭摝瀹?`fdt-handoff` 鎵嶈兘鍖归厤鍒板熀纭€鏍?`qcom,sm8150-cdp`

---

## 鍏€丟itHub Actions 鐨勫潙

### 21. artifact 涓嬭浇闇€瑕佺櫥褰?- **鐜拌薄**锛歚GET /actions/artifacts/<id>/zip` 鏈璇佽繑鍥?**401**
- **瑙ｆ硶**锛歸orkflow 閲岀敤 `gh release upload` 鎶?`boot.img` 鍙戝埌 release锛坮elease asset 鍏紑鍙笅锛?
### 22. 鍔犳楠ゅ悗 run 鐩存帴 `startup_failure`锛? 涓?job锛?- **鐜拌薄**锛歸orkflow 鏈夋晥锛坄state=active`锛夈€乊AML 鏈湴瑙ｆ瀽 OK锛屼絾 push 鍚?run 绔嬪嵆澶辫触涓旀病鏈変换浣?job
- **鍘熷洜**锛歚run:` 鍧楅噷鐩存帴鍐?`${{ github.repository }}` 鍔犱笂 `permissions` 鏀瑰姩瀵艰嚧瑙ｆ瀽闂锛堝叿浣撹Е鍙戞潯浠舵湭瀹屽叏纭锛?- **瑙ｆ硶**锛氳〃杈惧紡鏀?`env:`锛宍run:` 閲岀敤 `$REPO`锛涙敼瀹岀‘璁?run 鑳藉垱寤?job 鍐嶅姞澶嶆潅搴?
### 23. paths 杩囨护婕忎簡鐩綍
- **鐜拌薄**锛氫慨浜?`tools/android-raphael.py`锛孋I 娌¤Е鍙?- **鍘熷洜**锛歚on.push.paths` 閲屾病鏈?`tools/**`
- **瑙ｆ硶**锛氭柊澧炰换浣曢《灞傜洰褰曢兘瑕佸悓姝?paths

### 24. GitHub API 鏈璇?60 娆?灏忔椂
- **鐜拌薄**锛氳疆璇?run 鐘舵€佹椂 `API rate limit exceeded`
- **瑙ｆ硶**锛氳疆璇㈤棿闅?鈮?0 s锛屽嚭閿欏氨閫€閬块噸璇曪紱鍒鍗曚釜 run 楂橀鏌?
### 25. `continue-on-error` 浼氭妸澶辫触鏍囨垚缁垮嬀
- **鐜拌薄**锛歳un "鎴愬姛"锛屼絾 boot.img 鍏跺疄娌＄敓鎴?- **鍘熷洜**锛欸itHub 瀵?`continue-on-error: true` 鐨勫け璐ユ楠や篃鏄剧ず success
- **瑙ｆ硶**锛氭兂鐭ラ亾鐪熺粨鏋滐紝鐪嬭姝ラ鐨勬棩蹇楄€屼笉鏄粨璁猴紱鎴栬€呭埆鐢?continue-on-error 鎺╃洊鍏抽敭浜х墿

### 26. 澶ф枃浠舵帹涓嶄笂鍘?- **鐜拌薄**锛歚pre-receive hook declined`
- **鍘熷洜**锛氭彁浜ら噷甯︿簡 128 MB 鐨?`stock/clean/boot.img`锛岃秴杩?GitHub 100 MB 鍗曟枃浠堕檺鍒?- **瑙ｆ硶**锛歚.gitignore` 鎺掗櫎 `stock/clean/`锛坆oot.img 鐢?18 MB 鐨?gzip 杩涗粨搴擄級

---

## 涓冦€丳owerShell 鏈湴鑴氭湰

### 27. 鏁扮粍鐨?`-notmatch` 琛屼负鍙嶇洿瑙?- **鐜拌薄**锛歚adb devices` 鏄庢槑鏈夎澶囷紝鑴氭湰鍒ゆ柇"娌℃湁璁惧"
- **鍘熷洜**锛歚$devices -notmatch 'pattern'` 瀵?*鏁扮粍**杩斿洖"涓嶅尮閰嶇殑鍏冪礌"锛屼笉鏄竷灏斿€?- **瑙ｆ硶**锛氬厛 `-join "\`n"` 鎴愬瓧绗︿覆鍐嶅垽鏂?
### 28. `"$var: text"` 琚綋鎴愰┍鍔ㄥ櫒寮曠敤
- **鐜拌薄**锛歚Variable reference is not valid. ':' was not followed by a valid variable name character`
- **瑙ｆ硶**锛氬啓鎴?`"${var}: text"`

### 29. 榛樿鎵ц绛栫暐绂佹杩愯 .ps1
- **瑙ｆ硶**锛歚powershell -NoProfile -ExecutionPolicy Bypass -File script.ps1`

---

## 鍏€侀獙璇佹柟娉?
### 30. 鏃犱覆鍙ｆ椂鎬庝箞鍒ゆ柇鍐呮牳鏈夋病鏈夎捣鏉?- `fastboot boot` 鍚?*鍥?fastboot** = 鍐呮牳鎸備簡锛圓BL 鍥炶惤锛?- 娌℃湁 COM 鍙?= USB gadget 娌″垵濮嬪寲 = 鍐呮牳娌¤窇鍒?init
- pstore 绌虹櫧 = 鍐呮牳杩?ramoops 閮芥病閰嶅ソ锛堟垨姝诲緱鏇存棭锛?- **椤哄簭**锛氬厛鐪?USB 鏈夋病鏈夋柊鐨?COM 鍙ｏ紝姣旂湅灞忓箷鍙潬

### 31. 灞忓箷鐘舵€佹槸鏈€蹇殑淇″彿
- 鏈夎儗鍏?logo = 鑷冲皯 DSI 琚?bootloader 鍒濆鍖栬繃
- 鍏ㄩ粦 = 鍐呮牳鍙兘娌¤窇鍒版樉绀猴紝鎴?PMIC 娌′緵鐢?
---

## 涔濄€乸mOS/Nura 鐨勯厤鏂癸紙瀵圭収鐢級

浠?`nura/pmaports` 鐨?`linux-xiaomi-raphael/config-xiaomi-raphael.aarch64` 璇诲嚭鏉ョ殑锛屽€煎緱閫愭潯瀵圭収銆?
### 32. 浠栦滑涓嶇敤 mainline 鐨?EA8076 椹卞姩
- **鐜拌薄**锛歚# CONFIG_DRM_PANEL_SAMSUNG_AMS639RQ08 is not set`锛屾敼鐢?`CONFIG_DRM_PANEL_SS_EA8076_GLOBAL=y`
- **鍚箟**锛氫富绾?`panel-samsung-ams639rq08.c` 鍦ㄤ粬浠殑鏈哄櫒涓?*涓嶅鐢?*锛岃嚜宸卞啓浜嗕竴涓?`panel-ss-ea8076-global.c`锛堟湭涓婃父锛?- **褰卞搷**锛歁0锛堝惎鍔ㄥ埌 shell锛夋棤鎵€璋擄紱**M1 鐐瑰睆鏃跺鏋滈粦灞忥紝浼樺厛鎬€鐤戝畠**锛屼粠 pmaports 鎷夸粬浠殑椹卞姩

### 33. 浠栦滑鐢?append DTB锛屼笉寮€ FDT_HANDOFF
- `deviceinfo_append_dtb="true"`锛宑onfig 閲屾棦娌℃湁 `CONFIG_BUILTIN_DTB` 涔熸病鏈?`CONFIG_ARM64_FDT_HANDOFF`
- **鍚箟**锛氫粬浠殑璁惧鏍戞槸**鑷寘鍚?*鐨勶紙memory / reserved-memory 鍏ㄩ儴鍐欐锛夛紝鐩存帴杩藉姞杩?boot.img锛屽唴鏍哥敤瀹?- **瀵规瘮**锛氭垜浠綋鍓嶈蛋鐨勬槸 fdt-handoff锛堢户鎵?bootloader 鐨勫唴瀛樻槧灏勶級
- **缁撹**锛氫袱鏉¤矾閮芥垚绔嬨€侫锛坔andoff锛夊唴瀛樻槧灏勬洿鍑嗭紱B锛坅ppend锛夋洿绠€鍗曘€佹湁绀惧尯楠岃瘉銆?*A 涓嶈灏辨崲 B**

### 34. 浠栦滑鐨?config 鐩存帴鍗拌瘉浜?VA_BITS
```
CONFIG_ARM64_VA_BITS_48=y
# CONFIG_ARM64_VA_BITS_52 is not set
CONFIG_ARM64_PA_BITS_48=y
```
鍜屾垜鍦ㄨ俯鍧?10/11 閲屽啓鐨勫畬鍏ㄤ竴鑷达紝绛変簬绀惧尯鑳屼功銆?
### 35. pmaports 涔熻绋€鐤忓厠闅?```sh
git -c http.sslVerify=false clone --depth 1 --filter=blob:none --sparse \
  https://gitlab.nura.eco/nura/pmaports.git
cd pmaports
git sparse-checkout set 'device/archived/linux-xiaomi-raphael' \
                        'device/archived/device-xiaomi-raphael'
```
鍏ㄥ厠闅嗘槸鍑犲崄涓囨枃浠讹紝娌″繀瑕併€?
### 36. 鍥轰欢鍦?device 鍖呴噷鏈夋竻鍗?`device-xiaomi-raphael/APKBUILD` 鍜?`modules-initfs` 鍒椾簡鍐呮牳妯″潡涓庡浐浠舵潵婧愨€斺€擬1 涔嬪悗鐨?Wi-Fi / 鍩哄甫 / GPU 鍥轰欢鍙互鐩存帴鐓у畠浠?Android 鍒嗗尯鎻愬彇锛屼笉鐢ㄨ嚜宸辩寽銆?
### 37. initramfs 里的空目录会丢，mount 全失败
- **现象**：屏幕日志 `Run /init as init process` 之后紧接
  ```
  mount: mounting proc on /proc failed: No such file or directory
  mount: mounting sysfs on /sys failed: No such file or directory
  ```
  然后就没有然后了——gadget 永远起不来。
- **原因**：initramfs 的 `/proc`、`/sys`、`/dev` 是打包时 `mkdir` 出来的**空目录**，
  经 cpio 再进 boot.img 后不见了；init 第一件事就是 `mount -t proc proc /proc`，
  找不到挂载点直接失败，后面每条命令都跟着报废。
- **解法**：让 init 自己建，别信打包结果：
  ```sh
  mkdir -p /proc /sys /dev /dev/pts /run /tmp
  mount -t proc proc /proc
  ```
- **教训**：initramfs 的 init 要在最前面把挂载点建好，这是自制 init 的头号坑。

### 38. 修好之后才知道内核其实一直是好的
- 用 pmOS 内核（6.16.9）+ 我们的 initramfs 启动，屏幕直接滚出内核日志：
  `Console: switching to colour frame buffer device 135x146`、`msm_dpu bound`、
  `gcc-sm8150`、`rpmhpd` 全在正常 probe。
- 也就是说：**显示、时钟、电源域都是通的**，卡住的只是 userspace 的第一步。


### 39. GPU 的 IOMMU 狂刷 fault，把启动整个卡死
- **现象**：屏幕（console=tty0）滚出成千上万行
  ```
  arm-smmu 15000000.iommu: Unhandled context fault: fsr=0x402, iova=0x51c00000, sid=0x600
  arm-smmu 15000000.iommu: FSR = 00000402 [format=2, ...]
  ```
  内核永远到不了 init，USB gadget 起不来。
- **前置线索**：`adreno 2c00000.gpu: supply vdd not found, using dummy regulator`，
  然后是 `a630_sqe.fw loaded`、`a640_gmu.bin loaded`，随后开始 fault。
- **原因**：GPU 在 regulator / power domain 没就绪时就开始访问硬件，IOMMU 拒绝地址翻译，
  驱动重试 → 继续 fault，死循环。
- **解法（M0 阶段）**：设备树里直接关掉
  ```
  &gmu { status = "disabled"; };
  &gpu { status = "disabled"; };
  ```
  控制台救援路径不需要 GPU，等电源域理顺了再开。

### 40. linux-perpetua 7.3 内核在这台机器上一点日志都没有
- **现象**：`fastboot boot` 返回 `Booting OKAY`，之后既不回 bootloader（说明内核在跑），
  也没有 console 输出、没有 pstore、没有 USB gadget —— 屏幕花屏。
- **对比**：同样的 DTB、同样的打包方式，换成 pmOS 的 6.16.9 内核立刻能看到
  `Console: switching to colour frame buffer device 135x146` 和整片驱动日志。
- **含义**：问题在 7.3 内核本身（早期初始化，早于 console），不在硬件/DTB/打包。
- **下一步**：硬件串口（主板测试点）或逐项对比 config（ERRATUM / RANDOMIZE_BASE / 内存布局）。

### 41. 重打包 pmOS 的 initramfs 之后 GPU 才开始 fault
- **现象**：
  - pmOS 原始 boot.img（内核 + 原版 ramdisk）→ 能到 debug shell
  - pmOS 内核 + 解包替换 init 再重打包的 ramdisk → GPU fault
- **怀疑**：`cpio --reproducible -R 0:0` 或 zstd 重压缩改变了文件属性/顺序，
  导致 initramfs 内容与内核预期不符（固件/模块加载时机）。
- **待验证**：用原始 ramdisk + 自研打包器做对照（见下一条）。

### 42. 自研打包器与 mkbootimg 的 header 差异
逐字段对比 pmOS 的 boot.img 与 `tools/mkbootimg_v0.py` 生成的镜像：

| 字段 | pmOS | 自研 |
|---|---|---|
| kernel_size / kernel_addr | 16637470 / 0x8000 | 相同 |
| ramdisk_size / ramdisk_addr | 14918341 / 0x1000000 | 相同 |
| tags_addr / page_size | 0x100 / 4096 | 相同 |
| **second_addr** | 0x0F00000 | **0** |
| header 总大小 | 1632 | 1632 |

`second_size` 都是 0，理论上 second_addr 不参与，但为排除变量建议对齐成 0x0F00000。


### 43. 合并 pmOS initramfs 时 busybox 路径错位
- **现象**：把我们的 init 塞进 pmOS 的 initramfs 后，内核启动但 gadget 永远起不来，
  COM 口和 USB 网卡都没有。
- **原因**：pmOS 的 initramfs 把 busybox 放在 **`/usr/bin/busybox`**（还有 busybox-extras），
  而我们的 init 第一行是 `#!/bin/busybox sh` —— 这个文件不存在，`/init` 无法执行。
- **解法**：合并时补上链接
  ```sh
  mkdir -p root/bin
  ln -sf usr/bin/busybox root/bin/busybox
  ln -sf busybox root/bin/sh
  ```
- **教训**：跨 initramfs 复用脚本时，先 `cpio -t | grep busybox` 看清二进制到底在哪。

### 44. Windows 写的 shell 脚本带 CRLF，在 Linux 上直接报错
- **现象**：`sh: 7: set: Illegal option -`、`#!/bin/sh: not found`（BOM）
- **原因**：PowerShell 的 `Set-Content` 写 UTF-8 BOM + CRLF；
  dash 对行尾的 `\r` 零容忍，`set -eu\r` 就被当成非法选项。
- **解法**：用 Python 统一转换
  ```python
  t = p.read_text(encoding="utf-8-sig").replace("\r\n", "\n")
  p.write_text(t, encoding="utf-8", newline="\n")
  ```
- **教训**：所有要上传到 Linux 执行的 `.sh`，落盘前都过一遍 LF + 去 BOM。
