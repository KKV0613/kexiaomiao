<template>
  <!-- 猫学者徽记：品牌 / 书架角落 -->
  <svg
    v-if="variant === 'seal'"
    class="cat-art"
    viewBox="0 0 64 64"
    :width="size"
    :height="size"
    aria-hidden="true"
  >
    <circle cx="32" cy="32" r="30" fill="#2f4a3f" />
    <circle cx="32" cy="32" r="30" fill="none" stroke="#a98854" stroke-width="1.6" />
    <circle cx="32" cy="32" r="25.5" fill="none" stroke="#e9dfc9" stroke-width="0.9" opacity="0.55" />
    <path
      d="M20.5 27.8 19.4 16.8l10.4 6.5M43.5 27.8l1.1-11-10.4 6.5"
      fill="#f6efe0"
      stroke="#f6efe0"
      stroke-width="1.4"
      stroke-linejoin="round"
    />
    <path
      d="M32 21.6c-6.6 0-12.3 5.3-12.3 12 0 5.9 4.9 9.5 12.3 9.5s12.3-3.6 12.3-9.5c0-6.7-5.7-12-12.3-12Z"
      fill="#f6efe0"
    />
    <ellipse cx="23.5" cy="36.2" rx="2.6" ry="1.6" fill="#e3a79c" opacity="0.75" />
    <ellipse cx="40.5" cy="36.2" rx="2.6" ry="1.6" fill="#e3a79c" opacity="0.75" />
    <circle class="cat-blink" cx="27.6" cy="31.8" r="3.1" fill="none" stroke="#2f4a3f" stroke-width="1.3" />
    <circle class="cat-blink" cx="36.4" cy="31.8" r="3.1" fill="none" stroke="#2f4a3f" stroke-width="1.3" />
    <path d="M30.7 31.8h2.6" fill="none" stroke="#2f4a3f" stroke-width="1.2" />
    <circle cx="27.6" cy="31.9" r="1.15" fill="#2f4a3f" />
    <circle cx="36.4" cy="31.9" r="1.15" fill="#2f4a3f" />
    <circle cx="27.2" cy="31.4" r="0.45" fill="#fffdf7" />
    <circle cx="36.0" cy="31.4" r="0.45" fill="#fffdf7" />
    <path d="M30.8 36.4h2.4L32 37.9Z" fill="#c9827a" />
    <path
      d="M32 37.9c-.5 1.9-2.8 2.2-4 1M32 37.9c.5 1.9 2.8 2.2 4 1"
      fill="none"
      stroke="#2f4a3f"
      stroke-width="1.2"
      stroke-linecap="round"
    />
    <path
      d="M15.2 33.4l3.4-.5M48.8 33.4l-3.4-.5M16.4 38.6l3-.7M47.6 38.6l-3-.7"
      fill="none"
      stroke="#f6efe0"
      stroke-width="1.1"
      stroke-linecap="round"
      opacity="0.75"
    />
    <path
      d="M21.4 44.6c3.4 1.9 6.9 2.4 10.6 1.4 3.7 1 7.2 0.5 10.6-1.4"
      fill="none"
      stroke="#e9dfc9"
      stroke-width="1.1"
      stroke-linecap="round"
      opacity="0.8"
    />
  </svg>

  <!-- 猫学者读书：工作台头图 -->
  <svg
    v-else-if="variant === 'scholar'"
    class="cat-art"
    viewBox="0 0 220 200"
    :width="size"
    :height="size ? Number(size) * 0.91 : undefined"
    aria-hidden="true"
  >
    <circle cx="110" cy="104" r="94" fill="none" stroke="#c9b48c" stroke-width="1.2" opacity="0.55" />
    <circle cx="110" cy="104" r="86" fill="rgba(246, 239, 224, 0.06)" stroke="#c9b48c" stroke-width="1" opacity="0.4" />
    <!-- 星点 -->
    <path class="cat-twinkle" d="M30 52c.6 4.2 2.8 6.4 7 7-4.2.6-6.4 2.8-7 7-.6-4.2-2.8-6.4-7-7 4.2-.6 6.4-2.8 7-7Z" fill="#c9b48c" />
    <path class="cat-twinkle" d="M190 128c.5 3.4 2.3 5.2 5.7 5.7-3.4.5-5.2 2.3-5.7 5.7-.5-3.4-2.3-5.2-5.7-5.7 3.4-.5 5.2-2.3 5.7-5.7Z" fill="#c9b48c" opacity="0.8" />
    <circle cx="182" cy="44" r="3" fill="#c9b48c" opacity="0.7" />
    <circle cx="42" cy="142" r="2.4" fill="#e9dfc9" opacity="0.6" />

    <!-- 猫耳 -->
    <path d="M68 80 60 36 97 58Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M152 80 160 36 123 58Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M72 70 68 48 88 60Z" fill="#e0a398" />
    <path d="M148 70 152 48 132 60Z" fill="#e0a398" />

    <!-- 脸 -->
    <ellipse cx="110" cy="102" rx="52" ry="45" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.6" />
    <!-- 虎斑纹 -->
    <path d="M110 61v11M98 63l-4 8M122 63l4 8" fill="none" stroke="#d0a67b" stroke-width="3.2" stroke-linecap="round" />
    <!-- 圆框眼镜 -->
    <circle cx="89" cy="102" r="16" fill="rgba(201, 180, 140, 0.16)" stroke="#b99055" stroke-width="4" />
    <circle cx="131" cy="102" r="16" fill="rgba(201, 180, 140, 0.16)" stroke="#b99055" stroke-width="4" />
    <path d="M104.5 102h11M73 100 61 94M147 100l12-6" fill="none" stroke="#b99055" stroke-width="4" stroke-linecap="round" />
    <!-- 大眼睛 -->
    <g class="cat-blink">
      <circle cx="89" cy="103" r="5" fill="#1d2f28" />
      <circle cx="131" cy="103" r="5" fill="#1d2f28" />
      <circle cx="87.2" cy="101" r="1.9" fill="#fffdf7" />
      <circle cx="129.2" cy="101" r="1.9" fill="#fffdf7" />
      <circle cx="91" cy="105.2" r="0.9" fill="#fffdf7" opacity="0.8" />
      <circle cx="133" cy="105.2" r="0.9" fill="#fffdf7" opacity="0.8" />
    </g>
    <!-- 鼻、嘴、腮红、胡须 -->
    <path d="M106 114h8l-4 5Z" fill="#cf7f78" />
    <path d="M110 119q-5 5-10 1M110 119q5 5 10 1" fill="none" stroke="#1d2f28" stroke-width="2.2" stroke-linecap="round" />
    <ellipse cx="72" cy="117" rx="8" ry="4.6" fill="#e3a297" opacity="0.62" />
    <ellipse cx="148" cy="117" rx="8" ry="4.6" fill="#e3a297" opacity="0.62" />
    <path d="M58 108 36 103M58 116 39 120M162 108l22-5M162 116l21 4" fill="none" stroke="#e2d5bc" stroke-width="2" stroke-linecap="round" />

    <!-- 摊开的书 -->
    <path d="M34 154Q72 142 110 154Q148 142 186 154v38q-38-12-76 0-38-12-76 0Z" fill="#7a3038" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M43 157q32-10 67 1v28q-35-9-67 0Z" fill="#f9f3e6" />
    <path d="M177 157q-32-10-67 1v28q35-9 67 0Z" fill="#f3ecda" />
    <path d="M110 156v32" stroke="#1d2f28" stroke-width="2.2" />
    <path d="M53 166q18-4 43 2M53 173q18-4 43 2M124 168q25-6 43-2M124 175q25-6 43-2" fill="none" stroke="#b8ab95" stroke-width="2" stroke-linecap="round" />
    <!-- 搭在书上的圆爪 -->
    <ellipse cx="63" cy="155" rx="16" ry="11" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.4" />
    <ellipse cx="157" cy="155" rx="16" ry="11" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.4" />
    <path d="M58 150v7M64 149v8M153 150v7M159 149v8" stroke="#1d2f28" stroke-width="1.6" stroke-linecap="round" opacity="0.65" />
  </svg>

  <!-- 伏案小憩的猫：侧边栏页脚 -->
  <svg
    v-else-if="variant === 'sleep'"
    class="cat-art"
    viewBox="0 0 200 84"
    :width="size"
    :height="size ? Number(size) * 0.42 : undefined"
    aria-hidden="true"
  >
    <!-- 书堆 -->
    <rect x="34" y="62" width="104" height="10" rx="2.5" fill="#8a6a44" />
    <rect x="40" y="64.5" width="92" height="5" rx="1" fill="#e9dfca" opacity="0.85" />
    <rect x="42" y="51" width="90" height="10" rx="2.5" fill="#7a3038" />
    <rect x="48" y="53.5" width="78" height="5" rx="1" fill="#e9dfca" opacity="0.8" />
    <!-- 蜷睡的猫 -->
    <ellipse cx="112" cy="40" rx="41" ry="19" fill="#eadfca" />
    <path class="cat-tail" d="M78 46q-8 14 16 16 18 2 28-8" fill="none" stroke="#d5c4a6" stroke-width="6" stroke-linecap="round" />
    <circle cx="68" cy="36" r="18" fill="#f3ead8" />
    <path d="M54 26 53 11l13 10Z M82 26l1-15-13 10Z" fill="#f3ead8" />
    <path d="M57 25l-.5-7 6 4.5Z M79 25l.5-7-6 4.5Z" fill="#e0a398" />
    <ellipse cx="56" cy="40" rx="4" ry="2.4" fill="#e3a297" opacity="0.6" />
    <ellipse cx="80" cy="40" rx="4" ry="2.4" fill="#e3a297" opacity="0.6" />
    <path d="M60 35q3.2 3.4 6.4 0M70.6 35q3.2 3.4 6.4 0" fill="none" stroke="#243a31" stroke-width="1.9" stroke-linecap="round" />
    <path d="M66.6 39.5h3l-1.5 2.2Z" fill="#c9827a" />
    <path d="M51 38l-10-2M51 42l-9 3M85 38l10-2M85 42l9 3" fill="none" stroke="#243a31" stroke-width="1.3" stroke-linecap="round" opacity="0.55" />
    <text class="zzz" x="128" y="22" font-family="Georgia, 'Times New Roman', serif" font-size="16" font-weight="700" fill="#c9b48c">z</text>
    <text class="zzz zzz2" x="141" y="12" font-family="Georgia, 'Times New Roman', serif" font-size="11" font-weight="700" fill="#c9b48c" opacity="0.8">z</text>
  </svg>

  <!-- 讲课的猫：班级空状态 / 猫助教课堂提醒 -->
  <svg
    v-else-if="variant === 'teacher'"
    class="cat-art"
    viewBox="0 0 200 180"
    :width="size"
    :height="size ? Number(size) * 0.9 : undefined"
    aria-hidden="true"
  >
    <ellipse cx="78" cy="166" rx="52" ry="8" fill="rgba(47, 74, 63, 0.12)" />
    <!-- 小黑板与画架 -->
    <path d="M134 90 124 160M166 90l10 70" fill="none" stroke="#8a6a44" stroke-width="4" stroke-linecap="round" />
    <rect x="106" y="36" width="82" height="56" rx="4" fill="#2f4a3f" stroke="#1d2f28" stroke-width="2.4" />
    <rect x="111" y="41" width="72" height="46" rx="2" fill="none" stroke="#c9b48c" stroke-width="1" opacity="0.5" />
    <path d="M121 53h24M121 62h38M121 71h18" fill="none" stroke="#e9dfc9" stroke-width="2.2" stroke-linecap="round" opacity="0.88" />
    <path d="M163 68l3 4 6-8" fill="none" stroke="#e9b7a8" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" opacity="0.85" />
    <!-- 尾巴与身体 -->
    <path class="cat-tail" d="M40 150q-30-8-24-34" fill="none" stroke="#d9c7a8" stroke-width="11" stroke-linecap="round" />
    <path d="M32 160q-5-40 40-40t40 40q0 10-40 10t-40-10Z" fill="#eadfca" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <ellipse cx="72" cy="146" rx="18" ry="13" fill="#f8f1e3" />
    <!-- 耳朵 -->
    <path d="M41 74 33 41l28 16Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M103 74l8-33-28 16Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M42 67l-3-14 13 8Z" fill="#e0a398" />
    <path d="M102 67l3-14-13 8Z" fill="#e0a398" />
    <!-- 脸 -->
    <ellipse cx="72" cy="92" rx="42" ry="36" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.6" />
    <path d="M72 58v9M62 61l-3 7M82 61l3 7" fill="none" stroke="#d0a67b" stroke-width="3" stroke-linecap="round" />
    <!-- 圆框眼镜 -->
    <circle cx="56" cy="92" r="14" fill="rgba(201, 180, 140, 0.16)" stroke="#b99055" stroke-width="3.4" />
    <circle cx="88" cy="92" r="14" fill="rgba(201, 180, 140, 0.16)" stroke="#b99055" stroke-width="3.4" />
    <path d="M70 92h4M42 90l-10-5M102 90l10-5" fill="none" stroke="#b99055" stroke-width="3.2" stroke-linecap="round" />
    <g class="cat-blink">
      <circle cx="56" cy="93" r="4" fill="#1d2f28" />
      <circle cx="88" cy="93" r="4" fill="#1d2f28" />
      <circle cx="54.7" cy="91.6" r="1.5" fill="#fffdf7" />
      <circle cx="86.7" cy="91.6" r="1.5" fill="#fffdf7" />
    </g>
    <!-- 腮红/鼻/嘴/胡须 -->
    <ellipse cx="43" cy="103" rx="6.5" ry="3.8" fill="#e3a297" opacity="0.62" />
    <ellipse cx="101" cy="103" rx="6.5" ry="3.8" fill="#e3a297" opacity="0.62" />
    <path d="M69 104h6l-3 4Z" fill="#cf7f78" />
    <path d="M72 108q-4 4-8 1M72 108q4 4 8 1" fill="none" stroke="#1d2f28" stroke-width="2" stroke-linecap="round" />
    <path d="M34 96 18 92M34 103l-14 3M110 96l16-4M110 103l14 3" fill="none" stroke="#e2d5bc" stroke-width="2" stroke-linecap="round" />
    <!-- 举教鞭的前爪 -->
    <g class="cat-paw">
      <path d="M104 128q22-6 28-24" fill="none" stroke="#f3ead8" stroke-width="12" stroke-linecap="round" />
      <path d="M104 128q22-6 28-24" fill="none" stroke="#1d2f28" stroke-width="2" stroke-linecap="round" opacity="0.5" />
      <path d="M134 104 164 64" fill="none" stroke="#8a5a1f" stroke-width="3" stroke-linecap="round" />
      <circle cx="132" cy="106" r="9" fill="#f8f1e3" stroke="#1d2f28" stroke-width="2.3" />
      <path d="M129 103v5M133 102v5M136 104v4" stroke="#1d2f28" stroke-width="1.3" stroke-linecap="round" opacity="0.55" />
    </g>
  </svg>

  <!-- 书斋夜读：单猫 + 书堆 + 台灯，侧边栏页脚小景 -->
  <svg
    v-else-if="variant === 'study'"
    class="cat-art"
    viewBox="0 0 220 140"
    :width="size"
    :height="size ? Number(size) * 0.636 : undefined"
    aria-hidden="true"
  >
    <ellipse cx="110" cy="72" rx="102" ry="62" fill="rgba(246, 239, 224, 0.06)" stroke="rgba(201, 180, 140, 0.28)" stroke-width="1.1" />
    <!-- 台灯光晕 -->
    <path d="M160 68 148 117h62l-13-49Z" fill="rgba(246, 214, 140, 0.09)" />
    <!-- 台灯 -->
    <ellipse cx="181" cy="118" rx="16" ry="3.2" fill="#8a6a44" />
    <path d="M181 117V70" fill="none" stroke="#b08a52" stroke-width="3.4" stroke-linecap="round" />
    <path d="M158 65q2-18 23-20 21 2 23 20Z" fill="#d9c7a8" stroke="#8a6a44" stroke-width="2.2" stroke-linejoin="round" />
    <path d="M158 65h46" stroke="#8a6a44" stroke-width="2.2" stroke-linecap="round" />
    <ellipse cx="181" cy="68" rx="8" ry="3.4" fill="#f6df9e" opacity="0.9" />
    <!-- 书堆 -->
    <rect x="22" y="106" width="58" height="11" rx="2.5" fill="#7a3038" />
    <rect x="27" y="108.5" width="46" height="4.5" rx="1" fill="#e9dfca" opacity="0.85" />
    <rect x="27" y="96" width="50" height="10" rx="2.5" fill="#4f6f5a" />
    <rect x="32" y="98.2" width="38" height="4.2" rx="1" fill="#e9dfca" opacity="0.8" />
    <rect x="32" y="87" width="44" height="9" rx="2.5" fill="#b08a52" />
    <rect x="36" y="89" width="34" height="3.8" rx="1" fill="#f6efe0" opacity="0.75" />
    <!-- 桌面 -->
    <rect x="16" y="117" width="188" height="7" rx="3" fill="#8a6a44" />
    <path d="M22 117.5h176" stroke="#e9dfca" stroke-width="1.2" opacity="0.35" stroke-linecap="round" />
    <!-- 尾巴 -->
    <path class="cat-tail" d="M144 112q34-4 28-30" fill="none" stroke="#d9c7a8" stroke-width="10" stroke-linecap="round" />
    <!-- 身体 -->
    <path d="M78 117q-6-38 34-38t34 38Z" fill="#eadfca" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <!-- 耳朵 -->
    <path d="M87 73 80 43l27 15Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M137 73l7-30-27 15Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M88 66l-3-14 14 8Z" fill="#e0a398" />
    <path d="M136 66l3-14-14 8Z" fill="#e0a398" />
    <!-- 脸 -->
    <ellipse cx="112" cy="82" rx="34" ry="28" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.5" />
    <path d="M112 57v8M103 59l-3 6M121 59l3 6" fill="none" stroke="#d0a67b" stroke-width="2.6" stroke-linecap="round" />
    <g class="cat-blink">
      <circle cx="100" cy="83" r="4.2" fill="#1d2f28" />
      <circle cx="124" cy="83" r="4.2" fill="#1d2f28" />
      <circle cx="98.6" cy="81.4" r="1.6" fill="#fffdf7" />
      <circle cx="122.6" cy="81.4" r="1.6" fill="#fffdf7" />
    </g>
    <ellipse cx="88" cy="91" rx="6" ry="3.6" fill="#e3a297" opacity="0.62" />
    <ellipse cx="136" cy="91" rx="6" ry="3.6" fill="#e3a297" opacity="0.62" />
    <path d="M109 91h6l-3 4Z" fill="#cf7f78" />
    <path d="M112 95q-4 4-8 1M112 95q4 4 8 1" fill="none" stroke="#1d2f28" stroke-width="2" stroke-linecap="round" />
    <path d="M80 86 64 82M80 93l-14 3M144 86l16-4M144 93l14 3" fill="none" stroke="#e2d5bc" stroke-width="2" stroke-linecap="round" />
    <!-- 摊开的书 -->
    <path d="M76 100q18-6 36 0 18-6 36 0v17q-18-6-36 0-18-6-36 0Z" fill="#7a3038" stroke="#1d2f28" stroke-width="2.4" stroke-linejoin="round" />
    <path d="M82 101q13-5 28 1v14q-15-5-28 0Z" fill="#faf4e7" />
    <path d="M142 101q-13-5-28 1v14q15-5 28 0Z" fill="#f4eddb" />
    <path d="M112 101v15" stroke="#1d2f28" stroke-width="2" />
    <path d="M88 106q9-2 18 1M88 110q9-2 18 1M118 107q10-3 18-1M118 111q10-3 18-1" fill="none" stroke="#b8ab95" stroke-width="1.6" stroke-linecap="round" />
    <!-- 搭在书上的前爪 -->
    <ellipse cx="85" cy="104" rx="8.5" ry="6" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.1" />
    <ellipse cx="139" cy="104" rx="8.5" ry="6" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.1" />
  </svg>

  <!-- 举爪打招呼的猫：班级/消息/空状态通用 -->
  <svg
    v-else-if="variant === 'wave'"
    class="cat-art"
    viewBox="0 0 180 190"
    :width="size"
    :height="size ? Number(size) * 1.055 : undefined"
    aria-hidden="true"
  >
    <ellipse cx="90" cy="174" rx="52" ry="9" fill="rgba(47, 74, 63, 0.12)" />
    <!-- 尾巴 -->
    <path class="cat-tail" d="M128 152q30-8 24-34" fill="none" stroke="#d9c7a8" stroke-width="11" stroke-linecap="round" />
    <!-- 身体 -->
    <path d="M52 156q-6-42 38-42t38 42q0 12-38 12t-38-12Z" fill="#eadfca" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <!-- 肚皮 -->
    <ellipse cx="90" cy="148" rx="21" ry="16" fill="#f8f1e3" />
    <!-- 举起的爪子 -->
    <path class="cat-paw" d="M133 122q26-10 22-34" fill="none" stroke="#f3ead8" stroke-width="13" stroke-linecap="round" />
    <path class="cat-paw" d="M133 122q26-10 22-34" fill="none" stroke="#1d2f28" stroke-width="2.2" stroke-linecap="round" opacity="0.55" />
    <circle class="cat-paw" cx="156" cy="86" r="10" fill="#f8f1e3" stroke="#1d2f28" stroke-width="2.4" />
    <path class="cat-paw" d="M152 82v5M157 80v6M161 83v5" stroke="#1d2f28" stroke-width="1.4" stroke-linecap="round" opacity="0.55" />
    <!-- 学士帽 -->
    <path d="M48 58 90 42l42 16-42 16Z" fill="#2f4a3f" stroke="#1d2f28" stroke-width="2.4" stroke-linejoin="round" />
    <path d="M64 70v14q26 12 52 0V70" fill="#2f4a3f" stroke="#1d2f28" stroke-width="2.2" />
    <path d="M132 58v20" stroke="#a98854" stroke-width="2.6" stroke-linecap="round" />
    <circle cx="132" cy="80" r="4" fill="#a98854" />
    <!-- 耳朵 -->
    <path d="M54 84 46 50l30 16Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M126 84l8-34-30 16Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M56 76l-4-17 15 8Z" fill="#e0a398" />
    <path d="M124 76l4-17-15 8Z" fill="#e0a398" />
    <!-- 脸 -->
    <ellipse cx="90" cy="104" rx="44" ry="38" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.6" />
    <path d="M90 68v9M80 70l-3 7M100 70l3 7" fill="none" stroke="#d0a67b" stroke-width="3" stroke-linecap="round" />
    <!-- 眼睛 -->
    <g class="cat-blink">
      <circle cx="72" cy="102" r="5" fill="#1d2f28" />
      <circle cx="108" cy="102" r="5" fill="#1d2f28" />
      <circle cx="70.2" cy="100" r="1.9" fill="#fffdf7" />
      <circle cx="106.2" cy="100" r="1.9" fill="#fffdf7" />
      <circle cx="74" cy="104" r="0.9" fill="#fffdf7" opacity="0.8" />
      <circle cx="110" cy="104" r="0.9" fill="#fffdf7" opacity="0.8" />
    </g>
    <!-- 腮红/鼻/嘴/胡须 -->
    <ellipse cx="59" cy="113" rx="7" ry="4.2" fill="#e3a297" opacity="0.62" />
    <ellipse cx="121" cy="113" rx="7" ry="4.2" fill="#e3a297" opacity="0.62" />
    <path d="M87 112h6l-3 4Z" fill="#cf7f78" />
    <path d="M90 116q-4 4-8 1M90 116q4 4 8 1" fill="none" stroke="#1d2f28" stroke-width="2" stroke-linecap="round" />
    <path d="M46 105 28 101M46 113l-15 3M134 105l18-4M134 113l15 3" fill="none" stroke="#e2d5bc" stroke-width="2" stroke-linecap="round" />
    <!-- 铃铛 -->
    <path d="M70 138q20 8 40 0" fill="none" stroke="#7a3038" stroke-width="5" stroke-linecap="round" />
    <circle cx="90" cy="142" r="5.5" fill="#a98854" stroke="#1d2f28" stroke-width="1.8" />
  </svg>

  <!-- 趴着看书的猫：成绩空态/消息进度卡 -->
  <svg
    v-else-if="variant === 'reading'"
    class="cat-art"
    viewBox="0 0 200 130"
    :width="size"
    :height="size ? Number(size) * 0.65 : undefined"
    aria-hidden="true"
  >
    <ellipse cx="100" cy="118" rx="70" ry="8" fill="rgba(47, 74, 63, 0.1)" />
    <!-- 摊开的书 -->
    <path d="M42 86Q72 76 100 86Q128 76 158 86v26q-30-9-58 0-28-9-58 0Z" fill="#7a3038" stroke="#1d2f28" stroke-width="2.4" stroke-linejoin="round" />
    <path d="M49 88q25-8 51 1v22q-26-8-51 0Z" fill="#faf4e7" />
    <path d="M151 88q-25-8-51 1v22q26-8 51 0Z" fill="#f4eddb" />
    <path d="M100 87v24" stroke="#1d2f28" stroke-width="2" />
    <path d="M58 96q16-4 35 1M58 102q16-4 35 1M107 97q19-5 35-1M107 103q19-5 35-1" fill="none" stroke="#b8ab95" stroke-width="1.8" stroke-linecap="round" />
    <!-- 趴着的身体 -->
    <path class="cat-breathe" d="M62 86q-4-32 34-32 42 0 36 32Z" fill="#eadfca" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <!-- 尾巴 -->
    <path class="cat-tail" d="M130 82q30 4 32-18" fill="none" stroke="#d9c7a8" stroke-width="10" stroke-linecap="round" />
    <!-- 耳朵 -->
    <path d="M64 62 58 34l26 14Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M102 62l6-28-26 14Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M65 56l-3-13 13 8Z" fill="#e0a398" />
    <path d="M101 56l3-13-13 8Z" fill="#e0a398" />
    <!-- 脸 -->
    <ellipse cx="83" cy="72" rx="30" ry="24" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.5" />
    <g class="cat-blink">
      <circle cx="73" cy="72" r="4.2" fill="#1d2f28" />
      <circle cx="93" cy="72" r="4.2" fill="#1d2f28" />
      <circle cx="71.6" cy="70.4" r="1.6" fill="#fffdf7" />
      <circle cx="91.6" cy="70.4" r="1.6" fill="#fffdf7" />
    </g>
    <ellipse cx="61" cy="80" rx="5.5" ry="3.4" fill="#e3a297" opacity="0.62" />
    <ellipse cx="105" cy="80" rx="5.5" ry="3.4" fill="#e3a297" opacity="0.62" />
    <path d="M81 80h4l-2 3Z" fill="#cf7f78" />
    <path d="M83 83q-3 3-6 1M83 83q3 3 6 1" fill="none" stroke="#1d2f28" stroke-width="1.8" stroke-linecap="round" />
    <!-- 搭在书上的爪子 -->
    <ellipse cx="72" cy="88" rx="11" ry="8" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.2" />
    <ellipse cx="94" cy="88" rx="11" ry="8" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.2" />
    <path d="M68 85v5M73 84v6M90 85v5M95 84v6" stroke="#1d2f28" stroke-width="1.4" stroke-linecap="round" opacity="0.6" />
  </svg>

  <!-- 抱试卷的猫：成绩发布台 / 待发布状态 -->
  <svg
    v-else-if="variant === 'paper'"
    class="cat-art"
    viewBox="0 0 180 180"
    :width="size"
    :height="size"
    aria-hidden="true"
  >
    <ellipse cx="90" cy="168" rx="48" ry="8" fill="rgba(47, 74, 63, 0.12)" />
    <!-- 尾巴 -->
    <path class="cat-tail" d="M128 146q28-6 24-32" fill="none" stroke="#d9c7a8" stroke-width="11" stroke-linecap="round" />
    <!-- 身体 -->
    <path d="M52 152q-6-40 38-40t38 40q0 12-38 12t-38-12Z" fill="#eadfca" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <!-- 耳朵 -->
    <path d="M50 76 42 42l30 17Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M130 76l8-34-30 17Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M52 68l-4-16 15 8Z" fill="#e0a398" />
    <path d="M128 68l4-16-15 8Z" fill="#e0a398" />
    <!-- 脸 -->
    <ellipse cx="90" cy="96" rx="44" ry="38" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.6" />
    <path d="M90 60v9M80 62l-3 7M100 62l3 7" fill="none" stroke="#d0a67b" stroke-width="3" stroke-linecap="round" />
    <!-- 开心眯眼 -->
    <path d="M64 96q7-8 14 0M102 96q7-8 14 0" fill="none" stroke="#1d2f28" stroke-width="3.4" stroke-linecap="round" />
    <ellipse cx="58" cy="107" rx="7" ry="4.2" fill="#e3a297" opacity="0.62" />
    <ellipse cx="122" cy="107" rx="7" ry="4.2" fill="#e3a297" opacity="0.62" />
    <path d="M87 105h6l-3 4Z" fill="#cf7f78" />
    <path d="M90 109q-4 4-8 1M90 109q4 4 8 1" fill="none" stroke="#1d2f28" stroke-width="2" stroke-linecap="round" />
    <path d="M46 98 28 94M46 106l-15 3M134 98l18-4M134 106l15 3" fill="none" stroke="#e2d5bc" stroke-width="2" stroke-linecap="round" />
    <!-- 抱在怀里的试卷 -->
    <g class="cat-paper">
      <rect x="54" y="118" width="72" height="46" rx="4" fill="#fbf7ec" stroke="#1d2f28" stroke-width="2.4" />
      <path d="M64 130h30M64 139h44M64 148h22" stroke="#b8ab95" stroke-width="2.4" stroke-linecap="round" />
      <circle cx="112" cy="148" r="9" fill="none" stroke="#b23b3b" stroke-width="2.2" />
      <path d="M108 148l3 3 5-6" fill="none" stroke="#b23b3b" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" />
    </g>
    <!-- 两只抱卷爪 -->
    <ellipse cx="54" cy="136" rx="12" ry="8.5" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.2" />
    <ellipse cx="126" cy="136" rx="12" ry="8.5" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.2" />
    <path d="M50 133v5M55 132v6M122 133v5M127 132v6" stroke="#1d2f28" stroke-width="1.4" stroke-linecap="round" opacity="0.6" />
  </svg>

  <!-- 探头猫：卡片角落悄悄看一眼 -->
  <svg
    v-else
    class="cat-art"
    viewBox="0 0 140 90"
    :width="size"
    :height="size ? Number(size) * 0.64 : undefined"
    aria-hidden="true"
  >
    <path d="M14 90q0-40 56-40t56 40Z" fill="#eadfca" stroke="#1d2f28" stroke-width="2.6" stroke-linejoin="round" />
    <path d="M40 58 34 26l28 16Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M100 58l6-32-28 16Z" fill="#f3ead8" stroke="#1d2f28" stroke-width="2.5" stroke-linejoin="round" />
    <path d="M42 52l-4-14 14 8Z" fill="#e0a398" />
    <path d="M98 52l4-14-14 8Z" fill="#e0a398" />
    <ellipse cx="70" cy="64" rx="36" ry="26" fill="#f6eee0" stroke="#1d2f28" stroke-width="2.5" />
    <g class="cat-blink">
      <circle cx="56" cy="64" r="4.6" fill="#1d2f28" />
      <circle cx="84" cy="64" r="4.6" fill="#1d2f28" />
      <circle cx="54.4" cy="62.2" r="1.7" fill="#fffdf7" />
      <circle cx="82.4" cy="62.2" r="1.7" fill="#fffdf7" />
    </g>
    <ellipse cx="44" cy="73" rx="6" ry="3.6" fill="#e3a297" opacity="0.62" />
    <ellipse cx="96" cy="73" rx="6" ry="3.6" fill="#e3a297" opacity="0.62" />
    <path d="M67 73h6l-3 4Z" fill="#cf7f78" />
    <path d="M70 77q-4 4-8 1M70 77q4 4 8 1" fill="none" stroke="#1d2f28" stroke-width="2" stroke-linecap="round" />
    <path d="M30 90h80v6H30Z" fill="#2f4a3f" opacity="0.16" />
  </svg>
</template>

<script setup lang="ts">
withDefaults(
  defineProps<{
    variant?: 'seal' | 'scholar' | 'sleep' | 'wave' | 'reading' | 'paper' | 'peek' | 'teacher' | 'study'
    size?: number | string
  }>(),
  { variant: 'seal', size: 36 }
)
</script>

<style scoped>
.cat-art {
  display: block;
  flex-shrink: 0;
  user-select: none;
  overflow: visible;
}

/* 轻微猫猫动效：眨眼 / 摇尾 / 打盹 / 抱卷轻晃 */
.cat-blink {
  transform-box: fill-box;
  transform-origin: center;
  animation: cat-blink 5.2s ease-in-out infinite;
}

.cat-tail {
  transform-box: fill-box;
  transform-origin: left center;
  animation: cat-tail 3.6s ease-in-out infinite;
}

.cat-paw {
  transform-box: fill-box;
  transform-origin: 20% 80%;
  animation: cat-wave 2.4s ease-in-out infinite;
}

.zzz {
  animation: cat-zzz 3.2s ease-in-out infinite;
}

.zzz2 {
  animation-delay: 0.9s;
}

.cat-breathe {
  transform-box: fill-box;
  transform-origin: center bottom;
  animation: cat-breathe 4s ease-in-out infinite;
}

.cat-paper {
  transform-box: fill-box;
  transform-origin: center;
  animation: cat-paper 4.4s ease-in-out infinite;
}

.cat-twinkle {
  animation: cat-twinkle 4.8s ease-in-out infinite;
}

@keyframes cat-blink {
  0%, 44%, 50%, 100% { transform: scaleY(1); }
  47% { transform: scaleY(0.12); }
}

@keyframes cat-tail {
  0%, 100% { transform: rotate(0deg); }
  50% { transform: rotate(-7deg); }
}

@keyframes cat-wave {
  0%, 100% { transform: rotate(0deg); }
  50% { transform: rotate(-9deg); }
}

@keyframes cat-zzz {
  0%, 100% { transform: translateY(0); opacity: 0.85; }
  50% { transform: translateY(-4px); opacity: 0.45; }
}

@keyframes cat-breathe {
  0%, 100% { transform: scaleY(1); }
  50% { transform: scaleY(1.04); }
}

@keyframes cat-paper {
  0%, 100% { transform: rotate(0deg); }
  50% { transform: rotate(1.6deg); }
}

@keyframes cat-twinkle {
  0%, 100% { opacity: 0.55; }
  50% { opacity: 1; }
}

@media (prefers-reduced-motion: reduce) {
  .cat-blink,
  .cat-tail,
  .cat-paw,
  .zzz,
  .cat-breathe,
  .cat-paper,
  .cat-twinkle {
    animation: none !important;
  }
}
</style>