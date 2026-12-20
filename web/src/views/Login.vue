<template>
  <main class="login-page">
    <div class="login-shell">
      <section class="story-column" aria-label="课小喵平台插画">
        <figure class="scene-frame">
          <div ref="viewportRef" class="scene-viewport" @click="onSceneClick">
            <div
              ref="squareRef"
              class="scene-square"
              @pointermove="onSceneMove"
              @pointerdown="onSceneDown"
              @pointerleave="onSceneLeave"
            >
              <img
                class="scene-art"
                :src="studyScene"
                alt="温暖治愈插画风格的两只毛茸茸小猫在书桌前一起学习的场景"
                draggable="false"
              />

              <div class="eyes-layer" aria-hidden="true">
                <span
                  v-for="eye in eyes"
                  :key="eye.id"
                  class="cat-eye"
                  :class="`cat-eye--${eye.cat}`"
                  :style="eyeStyle(eye)"
                >
                  <span class="eye-iris">
                    <span class="eye-pupil"></span>
                    <span class="eye-glint"></span>
                    <span class="eye-glint eye-glint--small"></span>
                    <span class="eye-glint eye-glint--tiny"></span>
                  </span>
                </span>
              </div>

              <svg class="twinkle twinkle--one" viewBox="0 0 24 24" aria-hidden="true">
                <path d="M12 2.5c.8 5.7 3.8 8.7 9.5 9.5-5.7.8-8.7 3.8-9.5 9.5-.8-5.7-3.8-8.7-9.5-9.5 5.7-.8 8.7-3.8 9.5-9.5Z" />
              </svg>
              <svg class="twinkle twinkle--two" viewBox="0 0 24 24" aria-hidden="true">
                <path d="M12 2.5c.8 5.7 3.8 8.7 9.5 9.5-5.7.8-8.7 3.8-9.5 9.5-.8-5.7-3.8-8.7-9.5-9.5 5.7-.8 8.7-3.8 9.5-9.5Z" />
              </svg>
              <svg class="twinkle twinkle--three" viewBox="0 0 24 24" aria-hidden="true">
                <path d="M12 2.5c.8 5.7 3.8 8.7 9.5 9.5-5.7.8-8.7 3.8-9.5 9.5-.8-5.7-3.8-8.7-9.5-9.5 5.7-.8 8.7-3.8 9.5-9.5Z" />
              </svg>

              <div class="cat-bubble bubble--left" :class="{ 'is-visible': hoverCat === 0 && !formBubble }" aria-hidden="true">
                这题我会！
              </div>
              <div class="cat-bubble bubble--right" :class="{ 'is-visible': hoverCat === 1 && !formBubble }" aria-hidden="true">
                重点记下来
              </div>
              <div
                class="cat-bubble bubble--form"
                :class="{ 'is-visible': !!formBubble, 'is-success': formHint === 'success' }"
                role="status"
                aria-live="polite"
              >{{ formBubble }}</div>
            </div>

            <div class="sparks-layer" aria-hidden="true">
              <span
                v-for="spark in sparks"
                :key="spark.id"
                class="spark"
                :style="sparkStyle(spark)"
              >
                <svg v-if="spark.kind === 'star'" viewBox="0 0 24 24">
                  <path
                    d="M12 2.6 14.7 8.7 21.3 9.4 16.4 13.9 17.8 20.4 12 17 6.2 20.4 7.6 13.9 2.7 9.4 9.3 8.7 12 2.6Z"
                    fill="#F6C95B"
                    stroke="#2E2A2B"
                    stroke-width="2"
                    stroke-linejoin="round"
                  />
                </svg>
                <svg v-else viewBox="0 0 24 24">
                  <path
                    d="M12 20.2S4.6 15.8 4.6 10.4A4.2 4.2 0 0 1 12 7.6a4.2 4.2 0 0 1 7.4 2.8c0 5.4-7.4 9.8-7.4 9.8Z"
                    fill="#EE7389"
                    stroke="#2E2A2B"
                    stroke-width="2"
                    stroke-linejoin="round"
                  />
                </svg>
              </span>
            </div>
          </div>
          <figcaption class="plate-caption">
            <span class="plate-index">图 1</span>
            <span class="plate-rule" aria-hidden="true"></span>
            <span class="plate-title">课小喵 · 学习图景</span>
            <span class="hint-pill" aria-hidden="true">
              <svg viewBox="0 0 24 24" fill="none">
                <path
                  d="M5.4 3.6 18 10.9l-5.5 1.5-2.2 5.4L5.4 3.6Z"
                  fill="#FFFDF8"
                  stroke="currentColor"
                  stroke-width="2"
                  stroke-linejoin="round"
                />
              </svg>
              <span>晃晃鼠标，小猫会看向你</span>
            </span>
          </figcaption>
        </figure>
      </section>

      <section class="auth-column" aria-label="登录">
        <div class="auth-stack">
          <div class="login-panel">
            <header class="brand">
              <div class="brand-mark" aria-hidden="true">
                <svg viewBox="0 0 64 64">
                  <circle cx="32" cy="32" r="30" fill="#2f4a3f" />
                  <circle cx="32" cy="32" r="26" fill="none" stroke="#e9dfc9" stroke-width="1" opacity="0.55" />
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
                  <circle cx="27.6" cy="31.8" r="3.1" fill="none" stroke="#2f4a3f" stroke-width="1.3" />
                  <circle cx="36.4" cy="31.8" r="3.1" fill="none" stroke="#2f4a3f" stroke-width="1.3" />
                  <path d="M30.7 31.8h2.6" fill="none" stroke="#2f4a3f" stroke-width="1.2" />
                  <circle cx="27.6" cy="31.9" r="1.05" fill="#2f4a3f" />
                  <circle cx="36.4" cy="31.9" r="1.05" fill="#2f4a3f" />
                  <path
                    d="M30.8 36.4h2.4L32 37.8Z"
                    fill="#b08a52"
                  />
                  <path
                    d="M32 37.8c-.5 1.9-2.8 2.2-4 1M32 37.8c.5 1.9 2.8 2.2 4 1"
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
              </div>
              <div class="brand-copy">
                <span class="brand-name">课小喵</span>
                <span class="brand-sub">智能课程学习平台</span>
              </div>
              <div class="reader-id" aria-label="读者证编号 KXM-2026">
                <span class="reader-id-en">READER'S CARD</span>
                <span class="reader-id-cn">读者证 · No. KXM-2026</span>
              </div>
            </header>

            <div class="welcome">
              <h1>欢迎回到书斋</h1>
              <p>登录后继续你的课程、考试与问答。</p>
              <svg class="paw-stamp" viewBox="0 0 64 64" aria-hidden="true">
                <circle cx="32" cy="32" r="28.5" fill="none" stroke="currentColor" stroke-width="2" />
                <circle cx="32" cy="32" r="24" fill="none" stroke="currentColor" stroke-width="1" stroke-dasharray="2.2 2.6" />
                <ellipse cx="32" cy="38.5" rx="9.2" ry="7.4" fill="currentColor" />
                <ellipse cx="21.5" cy="29.5" rx="3.6" ry="4.6" fill="currentColor" transform="rotate(-18 21.5 29.5)" />
                <ellipse cx="28.2" cy="23.8" rx="3.4" ry="4.6" fill="currentColor" transform="rotate(-6 28.2 23.8)" />
                <ellipse cx="35.8" cy="23.8" rx="3.4" ry="4.6" fill="currentColor" transform="rotate(6 35.8 23.8)" />
                <ellipse cx="42.5" cy="29.5" rx="3.6" ry="4.6" fill="currentColor" transform="rotate(18 42.5 29.5)" />
              </svg>
            </div>

            <el-form class="login-form" :model="form" label-position="top" @submit.prevent="onSubmit">
              <el-form-item label="账号" prop="username">
                <el-input
                  v-model="form.username"
                  size="large"
                  placeholder="学号 / 工号"
                  clearable
                  autocomplete="username"
                  @focus="onFieldFocus('username')"
                  @blur="onFieldBlur"
                >
                  <template #prefix>
                    <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                      <circle cx="12" cy="8" r="3.6" />
                      <path d="M5.2 19.2c1.4-3.4 4-5 6.8-5s5.4 1.6 6.8 5" />
                    </svg>
                  </template>
                </el-input>
              </el-form-item>

              <el-form-item label="密码" prop="password">
                <el-input
                  v-model="form.password"
                  size="large"
                  type="password"
                  show-password
                  placeholder="请输入密码"
                  autocomplete="current-password"
                  @focus="onFieldFocus('password')"
                  @blur="onFieldBlur"
                >
                  <template #prefix>
                    <svg class="field-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                      <rect x="5" y="10.5" width="14" height="9.8" rx="3" />
                      <path d="M8.6 10.5V8a3.4 3.4 0 0 1 6.8 0v2.5" />
                      <circle cx="12" cy="15.4" r="1.25" fill="currentColor" stroke="none" />
                    </svg>
                  </template>
                </el-input>
              </el-form-item>

              <button class="submit-btn" type="submit" :disabled="loading" :aria-busy="loading">
                <span v-if="loading" class="btn-spinner" aria-hidden="true"></span>
                <span>{{ loading ? '登录中…' : '登 录' }}</span>
                <svg v-if="!loading" class="btn-arrow" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                  <path d="M5 12h13M13 6.5 18.5 12 13 17.5" />
                </svg>
              </button>
            </el-form>

            <div class="foot-note">
              <svg class="foot-icon" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                <circle cx="12" cy="12" r="8.8" />
                <path d="M12 10.8v5.1" />
                <circle cx="12" cy="7.8" r="1.05" fill="currentColor" stroke="none" />
              </svg>
              <p class="help-line">
                <span>首次登录？初始密码</span>
                <strong class="pwd-token">kxm123456</strong>
              </p>
            </div>

            <div class="reg-row">
              <button class="reg-link" type="button" @click="openReg">
                <span>教师没有账号？</span>
                <strong>教师注册</strong>
                <svg viewBox="0 0 24 24" fill="none" aria-hidden="true">
                  <path d="M5 12h13M13 6.5 18.5 12 13 17.5" />
                </svg>
              </button>
            </div>

            <!-- 演示入口默认隐藏；需要时在 web/.env.local 设 VITE_SHOW_DEMO=1 后重新启动 -->
            <div v-if="showDemo" class="accounts">
              <span class="accounts-title">演示账号（仅开发环境显示）</span>
              <div class="account-btns">
                <button type="button" class="account-btn account-btn--admin" @click="fill('admin', 'admin123')">
                  管理员
                </button>
                <button type="button" class="account-btn account-btn--teacher" @click="fill('teacher', 'teacher123')">
                  教师
                </button>
                <button type="button" class="account-btn account-btn--student" @click="fill('student', 'student123')">
                  学生
                </button>
              </div>
            </div>
          </div>
        </div>
      </section>
    </div>

    <el-dialog
      v-model="regVisible"
      title="教师注册"
      width="min(440px, calc(100vw - 32px))"
      class="login-reg-dialog"
      append-to-body
    >
      <el-form label-position="top">
        <el-form-item label="工号（T 或 L 开头 + 数字，如 T30101）">
          <el-input v-model="regForm.identifier" placeholder="T30101" />
        </el-form-item>
        <el-form-item label="姓名">
          <el-input v-model="regForm.name" placeholder="请输入真实姓名" />
        </el-form-item>
        <el-form-item label="学院">
          <el-input v-model="regForm.college" placeholder="如 计算机学院" />
        </el-form-item>
        <el-form-item label="密码（6-32 位）">
          <el-input v-model="regForm.password" type="password" show-password placeholder="请设置登录密码" />
        </el-form-item>
        <el-form-item label="手机号（选填）">
          <el-input v-model="regForm.phone" placeholder="选填" />
        </el-form-item>
      </el-form>
      <div class="reg-tip">注册后可直接登录使用；学生账号不支持自助注册，请使用管理员导入的学号。</div>
      <template #footer>
        <el-button @click="regVisible = false">取消</el-button>
        <el-button type="primary" :loading="regLoading" @click="submitReg">注册</el-button>
      </template>
    </el-dialog>
  </main>
</template>

<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { useUserStore } from '@/stores/user'
import { registerTeacher } from '@/api'
import studyScene from '@/assets/login-study.webp'

type CatKey = 'left' | 'right'

interface EyeSpec {
  id: string
  cat: CatKey
  cx: number
  cy: number
  w: number
  h: number
  tilt: number
  blink: number
  delay: number
}

interface Spark {
  id: number
  x: number
  y: number
  dx: number
  dy: number
  rot: number
  delay: number
  kind: 'star' | 'heart'
}

// 眼睛坐标基于 1536 × 1536 的插画原图
const ART_SIZE = 1536
const eyes: EyeSpec[] = [
  { id: 'left-l', cat: 'left', cx: 378, cy: 756, w: 120, h: 106, tilt: -5, blink: 5.6, delay: 0.1 },
  { id: 'left-r', cat: 'left', cx: 607, cy: 695, w: 98, h: 116, tilt: -8, blink: 5.6, delay: 0.1 },
  { id: 'right-l', cat: 'right', cx: 921, cy: 678, w: 98, h: 118, tilt: 2, blink: 5.2, delay: 0.9 },
  { id: 'right-r', cat: 'right', cx: 1137, cy: 733, w: 124, h: 122, tilt: 9, blink: 5.2, delay: 0.9 }
]

const CAT_HOTSPOTS: Array<{ cx: number; cy: number; r: number }> = [
  { cx: 500, cy: 790, r: 370 },
  { cx: 1020, cy: 760, r: 360 }
]

const IDLE_LOOKS: Array<{ x: number; y: number }> = [
  { x: 0.35, y: 0.22 },
  { x: -0.18, y: 0.86 },
  { x: -0.68, y: 0.18 },
  { x: 0.62, y: 0.48 },
  { x: 0.08, y: -0.12 }
]

function eyeStyle(eye: EyeSpec) {
  const pct = (value: number) => `${(value / ART_SIZE) * 100}%`
  return [
    `left:${pct(eye.cx)}`,
    `top:${pct(eye.cy)}`,
    `width:${pct(eye.w)}`,
    `height:${pct(eye.h)}`,
    `--tilt:${eye.tilt}deg`,
    `--blink-duration:${eye.blink}s`,
    `--blink-delay:${eye.delay}s`
  ].join(';')
}

function sparkStyle(spark: Spark) {
  return [
    `--x:${spark.x}px`,
    `--y:${spark.y}px`,
    `--dx:${spark.dx}px`,
    `--dy:${spark.dy}px`,
    `--rot:${spark.rot}deg`,
    `--delay:${spark.delay}ms`
  ].join(';')
}

const form = reactive({ username: '', password: '' })
const loading = ref(false)
const router = useRouter()
const route = useRoute()
const userStore = useUserStore()
const showDemo = import.meta.env.VITE_SHOW_DEMO === '1'

// 教师自助注册
const regVisible = ref(false)
const regLoading = ref(false)
const regForm = reactive({ identifier: '', name: '', college: '', password: '', phone: '' })

function openReg() {
  regForm.identifier = ''
  regForm.name = ''
  regForm.college = ''
  regForm.password = ''
  regForm.phone = ''
  regVisible.value = true
}

async function submitReg() {
  if (!regForm.identifier || !regForm.name || !regForm.college || !regForm.password) {
    ElMessage.warning('请填写工号、姓名、学院和密码')
    return
  }
  if (!/^[TL]\d{4,}$/.test(regForm.identifier.trim().toUpperCase())) {
    ElMessage.warning('教师工号须为 T 或 L 开头 + 数字（如 T30101）')
    return
  }
  if (regForm.password.length < 6) {
    ElMessage.warning('密码至少 6 位')
    return
  }
  regLoading.value = true
  try {
    await registerTeacher({
      identifier: regForm.identifier.trim().toUpperCase(),
      name: regForm.name.trim(),
      college: regForm.college.trim(),
      password: regForm.password,
      phone: regForm.phone.trim() || undefined
    })
    ElMessage.success('注册成功，请使用工号登录')
    form.username = regForm.identifier.trim().toUpperCase()
    form.password = regForm.password
    regVisible.value = false
  } catch (e) {
    // 错误提示已由拦截器处理
  } finally {
    regLoading.value = false
  }
}

function fill(username: string, password: string) {
  form.username = username
  form.password = password
}

// —— 登录聚焦 / 成功时的猫猫气泡反馈 ——
type FormHint = '' | 'username' | 'password' | 'success'
const FORM_BUBBLES: Record<Exclude<FormHint, ''>, string> = {
  username: '今天也来读书啦',
  password: '我帮你看着密码哦',
  success: '请进，今天一起读书吧'
}
const formHint = ref<FormHint>('')
const formBubble = computed(() => (formHint.value ? FORM_BUBBLES[formHint.value] : ''))
let formHintTimer: number | undefined

function onFieldFocus(kind: 'username' | 'password') {
  window.clearTimeout(formHintTimer)
  if (formHint.value === 'success') return
  formHint.value = kind
}

function onFieldBlur() {
  window.clearTimeout(formHintTimer)
  formHintTimer = window.setTimeout(() => {
    if (formHint.value !== 'success') formHint.value = ''
  }, 380)
}

async function onSubmit() {
  if (!form.username || !form.password) {
    ElMessage.warning('请输入账号和密码')
    return
  }
  if (loading.value) return
  loading.value = true
  try {
    await userStore.login(form.username, form.password)
    await userStore.loadProfile()
    // 登录成功：猫猫道一声“请进”，星星轻爆一下再跳转，让成功反馈看得见
    window.clearTimeout(formHintTimer)
    formHint.value = 'success'
    burstFromCats()
    ElMessage.success('登录成功')
    const redirect = (route.query.redirect as string) || '/dashboard'
    await new Promise((resolve) => window.setTimeout(resolve, reduceMotion ? 420 : 720))
    router.replace(redirect)
  } catch (e) {
    // 错误提示已在拦截器统一处理
  } finally {
    loading.value = false
  }
}

// —— 小猫互动：眼睛跟随、待机张望、悬停气泡、点击星星 ——
const viewportRef = ref<HTMLElement | null>(null)
const squareRef = ref<HTMLElement | null>(null)
const hoverCat = ref<number | null>(null)
const sparks = ref<Spark[]>([])

const pointer = { x: 0, y: 0, lastMove: 0 }
const idleLook = { ...IDLE_LOOKS[0] }
let idleIndex = 0
let eyeNodes: HTMLElement[] = []
let irisNodes: HTMLElement[] = []
let rafPending = false
let idleInterval: number | undefined
let idleTimer: number | undefined
let sparkSeq = 0
let bubbleTimer: number | undefined
let reduceMotion = false
const sparkTimers = new Set<number>()

const clampUnit = (value: number) => Math.max(-1, Math.min(1, value))

function setIris(index: number, rect: DOMRect, nx: number, ny: number) {
  const iris = irisNodes[index]
  if (!iris) return
  const maxX = rect.width * 0.085
  const maxY = rect.height * 0.065
  iris.style.transform = `translate3d(${(nx * maxX).toFixed(2)}px, ${(ny * maxY).toFixed(2)}px, 0)`
}

function updateEyes() {
  rafPending = false
  if (!eyeNodes.length || reduceMotion) return
  const tracking = pointer.lastMove > 0 && performance.now() - pointer.lastMove < 2800

  if (tracking) {
    eyeNodes.forEach((eye, index) => {
      const rect = eye.getBoundingClientRect()
      const cx = rect.left + rect.width / 2
      const cy = rect.top + rect.height / 2
      const dx = pointer.x - cx
      const dy = pointer.y - cy
      const dist = Math.hypot(dx, dy)
      const reach = Math.min(1, dist / Math.max(150, rect.width * 7))
      const nx = dist < 1 ? 0 : (dx / dist) * reach
      const ny = dist < 1 ? 0 : (dy / dist) * reach
      setIris(index, rect, nx, ny)
    })
    return
  }

  eyeNodes.forEach((eye, index) => {
    const rect = eye.getBoundingClientRect()
    const spread = index % 2 === 0 ? 0.05 : -0.05
    const nx = clampUnit(idleLook.x + spread)
    const ny = clampUnit(idleLook.y * 0.86 + (index >> 1) * 0.04)
    setIris(index, rect, nx, ny)
  })
}

function scheduleEyes() {
  if (rafPending || reduceMotion) return
  rafPending = true
  window.requestAnimationFrame(updateEyes)
}

function onPointerMove(event: PointerEvent) {
  pointer.x = event.clientX
  pointer.y = event.clientY
  pointer.lastMove = performance.now()
  scheduleEyes()

  window.clearTimeout(idleTimer)
  idleTimer = window.setTimeout(() => {
    idleIndex = (idleIndex + 1) % IDLE_LOOKS.length
    Object.assign(idleLook, IDLE_LOOKS[idleIndex])
    scheduleEyes()
  }, 2800)
}

function onWindowLeave(event: MouseEvent) {
  if (event.relatedTarget === null) {
    pointer.lastMove = 0
    scheduleEyes()
  }
}

function pickCat(clientX: number, clientY: number): number | null {
  if (!squareRef.value) return null
  const rect = squareRef.value.getBoundingClientRect()
  const x = ((clientX - rect.left) / rect.width) * ART_SIZE
  const y = ((clientY - rect.top) / rect.height) * ART_SIZE
  let found: number | null = null
  let best = Number.POSITIVE_INFINITY
  CAT_HOTSPOTS.forEach((cat, index) => {
    const distance = Math.hypot(x - cat.cx, y - cat.cy)
    if (distance < cat.r && distance < best) {
      best = distance
      found = index
    }
  })
  return found
}

function onSceneMove(event: PointerEvent) {
  if (event.pointerType === 'touch') return
  window.clearTimeout(bubbleTimer)
  hoverCat.value = pickCat(event.clientX, event.clientY)
}

function onSceneDown(event: PointerEvent) {
  if (event.pointerType === 'mouse') return
  const picked = pickCat(event.clientX, event.clientY)
  if (picked === null) return
  hoverCat.value = picked
  window.clearTimeout(bubbleTimer)
  bubbleTimer = window.setTimeout(() => {
    hoverCat.value = null
  }, 2000)
}

function onSceneLeave(event: PointerEvent) {
  if (event.pointerType === 'touch') return
  window.clearTimeout(bubbleTimer)
  hoverCat.value = null
}

function spawnSparks(x: number, y: number, count: number) {
  if (reduceMotion) return
  const created: Spark[] = []
  for (let i = 0; i < count; i += 1) {
    const angle = -Math.PI * 0.86 + (Math.PI * 0.72 * i) / (count - 1) + (Math.random() - 0.5) * 0.2
    const distance = 52 + Math.random() * 56
    created.push({
      id: sparkSeq++,
      x,
      y,
      dx: Math.cos(angle) * distance,
      dy: Math.sin(angle) * distance,
      rot: (Math.random() - 0.5) * 110,
      delay: i * 24,
      kind: i % 3 === 1 ? 'heart' : 'star'
    })
  }
  sparks.value = [...sparks.value, ...created]
  const ids = new Set(created.map((spark) => spark.id))
  const timer = window.setTimeout(() => {
    sparks.value = sparks.value.filter((spark) => !ids.has(spark.id))
    sparkTimers.delete(timer)
  }, 950)
  sparkTimers.add(timer)
}

function burstFromCats() {
  if (!viewportRef.value) return
  const rect = viewportRef.value.getBoundingClientRect()
  spawnSparks(rect.width * 0.5, rect.height * 0.28, 11)
}

function onSceneClick(event: MouseEvent) {
  if (reduceMotion || !viewportRef.value) return
  const rect = viewportRef.value.getBoundingClientRect()
  spawnSparks(event.clientX - rect.left, event.clientY - rect.top, 7)
}

onMounted(() => {
  reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  if (!squareRef.value) return
  eyeNodes = Array.from(squareRef.value.querySelectorAll<HTMLElement>('.cat-eye'))
  irisNodes = Array.from(squareRef.value.querySelectorAll<HTMLElement>('.eye-iris'))
  if (reduceMotion) return

  window.addEventListener('pointermove', onPointerMove, { passive: true })
  window.addEventListener('pointerdown', onPointerMove, { passive: true })
  window.addEventListener('resize', scheduleEyes, { passive: true })
  window.addEventListener('scroll', scheduleEyes, { passive: true })
  document.addEventListener('mouseout', onWindowLeave)

  idleInterval = window.setInterval(() => {
    if (pointer.lastMove > 0 && performance.now() - pointer.lastMove < 2800) return
    idleIndex = (idleIndex + 1) % IDLE_LOOKS.length
    Object.assign(idleLook, IDLE_LOOKS[idleIndex])
    scheduleEyes()
  }, 2600)

  scheduleEyes()
})

onBeforeUnmount(() => {
  window.removeEventListener('pointermove', onPointerMove)
  window.removeEventListener('pointerdown', onPointerMove)
  window.removeEventListener('resize', scheduleEyes)
  window.removeEventListener('scroll', scheduleEyes)
  document.removeEventListener('mouseout', onWindowLeave)
  window.clearInterval(idleInterval)
  window.clearTimeout(idleTimer)
  window.clearTimeout(bubbleTimer)
  window.clearTimeout(formHintTimer)
  sparkTimers.forEach((timer) => window.clearTimeout(timer))
  sparkTimers.clear()
})
</script>

<style scoped>
.login-page {
  --paper: #f4efe4;
  --paper-bright: #fcfaf4;
  --paper-soft: #f5f0e5;
  --ink: #232a26;
  --ink-soft: #5e6259;
  --ink-faint: #77766b;
  --berry: #2f4a3f;
  --berry-deep: #243a31;
  --berry-soft: #7b9a84;
  --butter: #c2a062;
  --sky: #d9dfd2;
  --line: #d6ccba;
  --brass: #a98854;
  --oxblood: #7a3038;
  --serif: 'Noto Serif SC', 'Source Han Serif SC', 'Songti SC', STSong, SimSun, Georgia, serif;

  position: relative;
  min-height: 100%;
  overflow: hidden;
  overflow: clip;
  color: var(--ink);
  font-family: var(--serif);
  background:
    radial-gradient(52% 62% at 18% 34%, rgba(226, 216, 197, 0.62) 0%, rgba(226, 216, 197, 0) 72%),
    radial-gradient(44% 58% at 88% 16%, rgba(214, 222, 209, 0.42) 0%, rgba(214, 222, 209, 0) 72%),
    radial-gradient(50% 52% at 82% 88%, rgba(232, 220, 200, 0.48) 0%, rgba(232, 220, 200, 0) 70%),
    #f4efe4;
}

.login-page::before {
  content: '';
  position: absolute;
  inset: 20px;
  z-index: 0;
  border: 1px solid rgba(47, 74, 63, 0.16);
  pointer-events: none;
}

.login-page::after {
  content: '';
  position: absolute;
  inset: 25px;
  z-index: 0;
  border: 1px solid rgba(169, 136, 84, 0.14);
  pointer-events: none;
}

.login-page *,
.login-page *::before,
.login-page *::after {
  box-sizing: border-box;
}

.login-shell {
  position: relative;
  z-index: 1;
  width: 100%;
  max-width: 1300px;
  min-height: 100vh;
  margin: 0 auto;
  padding: 40px;
  display: grid;
  grid-template-columns: minmax(0, 620px) 440px;
  gap: clamp(44px, 4.8vw, 76px);
  align-items: center;
  justify-content: center;
}

/* —— 左侧：学术图版式学习场景 —— */
.story-column {
  width: 100%;
  min-width: 0;
}

.scene-frame {
  position: relative;
  width: 100%;
  margin: 0;
  padding: 12px 12px 0;
  background: #fbf8f1;
  border: 1px solid #cfc4ae;
  box-shadow:
    0 22px 46px -30px rgba(48, 43, 33, 0.42),
    0 4px 12px -8px rgba(48, 43, 33, 0.16);
}

.scene-frame::before {
  content: '';
  position: absolute;
  inset: 5px;
  z-index: 5;
  border: 1px solid rgba(47, 74, 63, 0.18);
  pointer-events: none;
}

.scene-viewport {
  position: relative;
  overflow: hidden;
  width: 100%;
  aspect-ratio: 1 / 1;
  background: #efe8da;
  cursor: pointer;
  isolation: isolate;
}

.scene-square {
  position: relative;
  width: 100%;
  aspect-ratio: 1 / 1;
  transform-origin: 50% 50%;
}

.scene-art {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  user-select: none;
  -webkit-user-drag: none;
  pointer-events: none;
  /* 将明亮插画压成温和的图版印刷色调，保留暖棕纸感 */
  filter: sepia(0.2) grayscale(0.24) saturate(0.7) contrast(1.03) brightness(0.985);
}

.plate-caption {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 11px 2px 12px;
  color: var(--ink-soft);
  font-size: 12px;
  line-height: 1.2;
  letter-spacing: 0.06em;
}

.plate-index {
  color: var(--oxblood);
  font-weight: 700;
  letter-spacing: 0.12em;
}

.plate-rule {
  width: 24px;
  height: 1px;
  background: #b8ab95;
}

.plate-title {
  color: #475048;
  font-weight: 600;
}

.eyes-layer {
  position: absolute;
  inset: 0;
  z-index: 2;
  pointer-events: none;
}

.cat-eye {
  --iris-mid: #7f7864;
  --iris-deep: #322f27;
  --iris-glow: #e9dfc4;
  position: absolute;
  display: block;
  overflow: hidden;
  border-color: #2d2924;
  border-style: solid;
  /* 手绘墨线感：上眼睑更重，下缘收细 */
  border-width: 0.52cqw 0.36cqw 0.3cqw 0.36cqw;
  border-radius: 54% 50% 49% 52% / 58% 55% 46% 47%;
  /* 整个眼球是温润的深棕玻璃珠，只留一圈深色眼缘 */
  background: radial-gradient(ellipse at 50% 78%, #8a7b64 0%, #463c31 34%, #241f1a 70%, #131110 100%);
  box-shadow:
    inset 0 0.45cqw 0.65cqw rgba(16, 12, 8, 0.55),
    0 0.22cqw 0.45cqw rgba(62, 46, 32, 0.22);
  transform: translate(-50%, -50%) rotate(var(--tilt)) scaleY(1);
  transform-origin: 50% 50%;
  animation: eye-blink var(--blink-duration) ease-in-out var(--blink-delay) infinite;
  will-change: transform;
}

.cat-eye::before {
  content: '';
  position: absolute;
  inset: -1px;
  z-index: 4;
  border-radius: inherit;
  background: #2d2924;
  opacity: 0;
  animation: eye-lid var(--blink-duration) ease-in-out var(--blink-delay) infinite;
  pointer-events: none;
}

.cat-eye::after {
  content: '';
  position: absolute;
  inset: 0;
  z-index: 3;
  border-radius: inherit;
  background:
    linear-gradient(180deg, rgba(14, 11, 8, 0.3) 0%, rgba(14, 11, 8, 0) 22%),
    linear-gradient(0deg, rgba(232, 220, 196, 0.16) 0%, rgba(232, 220, 196, 0) 20%);
  pointer-events: none;
}

.cat-eye--left {
  --iris-mid: #93815f;
  --iris-deep: #3a3225;
  --iris-glow: #eadfc4;
}

.cat-eye--right {
  --iris-mid: #7d806b;
  --iris-deep: #2e322b;
  --iris-glow: #e4dfc8;
}

.scene-viewport {
  container-type: inline-size;
}

.eye-iris {
  position: absolute;
  left: 9%;
  top: 8%;
  width: 82%;
  height: 84%;
  border-radius: 50% 50% 48% 52% / 52% 52% 48% 48%;
  background: radial-gradient(ellipse at 48% 36%, var(--iris-mid) 0%, var(--iris-deep) 62%, #110d0c 100%);
  box-shadow:
    inset 0 0.34cqw 0.56cqw rgba(8, 5, 4, 0.58),
    inset 0 -0.3cqw 0.46cqw rgba(255, 246, 220, 0.16);
  transition: transform 0.15s cubic-bezier(0.22, 0.86, 0.3, 1.08);
  will-change: transform;
}

.eye-iris::before {
  content: '';
  position: absolute;
  left: 17%;
  right: 17%;
  bottom: 7%;
  height: 26%;
  border-radius: 50%;
  background: var(--iris-glow);
  filter: blur(0.5cqw);
  opacity: 0.78;
  pointer-events: none;
}

.eye-pupil {
  position: absolute;
  inset: 11% 15% 24% 15%;
  border-radius: 50% 50% 48% 48% / 51% 51% 49% 49%;
  background: radial-gradient(circle at 46% 32%, #332922 0%, #1a1310 54%, #090605 100%);
}

.eye-glint {
  position: absolute;
  top: 9%;
  left: 13%;
  width: 41%;
  aspect-ratio: 1;
  border-radius: 52% 48% 50% 50% / 46% 52% 48% 54%;
  background: radial-gradient(circle at 36% 32%, #ffffff 0%, #fffdf5 68%, #f7edda 100%);
  box-shadow: 0 0 0.42cqw rgba(255, 250, 235, 0.52);
  transform: rotate(-14deg);
}

.eye-glint--small {
  top: auto;
  left: auto;
  right: 15%;
  bottom: 13%;
  width: 16%;
  opacity: 0.94;
  transform: rotate(12deg);
}

.eye-glint--tiny {
  top: 15%;
  left: auto;
  right: 17%;
  width: 9%;
  opacity: 0.9;
  box-shadow: none;
  transform: none;
}

@keyframes eye-blink {
  0%,
  90%,
  100% {
    transform: translate(-50%, -50%) rotate(var(--tilt)) scaleY(1);
  }
  93.5%,
  95.5% {
    transform: translate(-50%, -50%) rotate(var(--tilt)) scaleY(0.09);
  }
}

@keyframes eye-lid {
  0%,
  90%,
  100% {
    opacity: 0;
  }
  92.8%,
  96% {
    opacity: 1;
  }
}

.twinkle {
  display: none;
  position: absolute;
  z-index: 3;
  width: 2.8%;
  aspect-ratio: 1;
  pointer-events: none;
  fill: #f5c95f;
  stroke: rgba(46, 42, 43, 0.42);
  stroke-width: 1.2;
  animation: twinkle 3.8s ease-in-out infinite;
}

.twinkle--one {
  top: 14%;
  left: 21%;
}

.twinkle--two {
  top: 13%;
  right: 19%;
  width: 2.2%;
  animation-delay: 1.1s;
  animation-duration: 4.4s;
}

.twinkle--three {
  top: 27%;
  left: 47%;
  width: 1.9%;
  animation-delay: 2.1s;
  animation-duration: 3.4s;
}

@keyframes twinkle {
  0%,
  100% {
    opacity: 0.28;
    transform: scale(0.72) rotate(0deg);
  }
  50% {
    opacity: 0.95;
    transform: scale(1) rotate(12deg);
  }
}

.cat-bubble {
  position: absolute;
  z-index: 4;
  padding: 7px 11px;
  border: 1px solid #36463d;
  border-radius: 3px;
  background: #fbf7ee;
  color: #26332c;
  font-family: var(--serif);
  font-size: clamp(11px, 1.45cqw, 13.5px);
  font-weight: 700;
  line-height: 1.25;
  letter-spacing: 0.05em;
  white-space: nowrap;
  box-shadow: 0 8px 16px -10px rgba(35, 43, 37, 0.35);
  opacity: 0;
  pointer-events: none;
  transform: translate(-50%, 6px) scale(0.96);
  transform-origin: 50% 100%;
  transition:
    opacity 0.18s ease,
    transform 0.26s cubic-bezier(0.22, 1, 0.36, 1);
}

.cat-bubble::after {
  content: '';
  position: absolute;
  left: 50%;
  bottom: -5px;
  width: 8px;
  height: 8px;
  border-right: 1px solid #36463d;
  border-bottom: 1px solid #36463d;
  background: #fbf7ee;
  border-radius: 0 0 2px 0;
  transform: translateX(-50%) rotate(45deg);
}

.cat-bubble.is-visible {
  opacity: 1;
  transform: translate(-50%, 0) scale(1);
}

.bubble--left {
  left: 31%;
  top: 16%;
}

.bubble--right {
  left: 66%;
  top: 14%;
}

.bubble--form {
  left: 50%;
  top: 8.5%;
  z-index: 5;
  padding: 8px 13px;
  border-color: #2f4a3f;
  color: #22382f;
  letter-spacing: 0.06em;
}

.cat-bubble.is-success {
  background: #f7f2df;
  border-color: #2f4a3f;
  color: #22382f;
}

.cat-bubble.is-success::after {
  background: #f7f2df;
}

.hint-pill {
  margin-left: auto;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 0;
  color: #6d6d61;
  font-size: 11.5px;
  font-weight: 500;
  line-height: 1.2;
  letter-spacing: 0.04em;
  white-space: nowrap;
  pointer-events: none;
}

.hint-pill svg {
  width: 15px;
  height: 15px;
  color: #53665a;
  animation: cursor-nudge 3.6s ease-in-out infinite;
}

@keyframes cursor-nudge {
  0%,
  100% {
    transform: translate(0, 0) rotate(0deg);
  }
  50% {
    transform: translate(2px, -2px) rotate(-6deg);
  }
}

.sparks-layer {
  display: none;
  position: absolute;
  inset: 0;
  z-index: 6;
  overflow: hidden;
  pointer-events: none;
}

.spark {
  position: absolute;
  left: var(--x);
  top: var(--y);
  display: block;
  width: clamp(16px, 2.2cqw, 22px);
  aspect-ratio: 1;
  opacity: 0;
  animation: spark-fly 0.78s cubic-bezier(0.16, 0.84, 0.34, 1) var(--delay) both;
}

.spark svg {
  display: block;
  width: 100%;
  height: 100%;
}

@keyframes spark-fly {
  0% {
    opacity: 0;
    transform: translate(-50%, -50%) scale(0.35) rotate(0deg);
  }
  18% {
    opacity: 1;
  }
  100% {
    opacity: 0;
    transform: translate(calc(-50% + var(--dx)), calc(-50% + var(--dy))) scale(1.05) rotate(var(--rot));
  }
}

/* —— 右侧：学院读者证式登录卡 —— */
.auth-column {
  position: relative;
  z-index: 2;
  width: 100%;
  max-width: 440px;
  min-width: 0;
}

.auth-stack {
  position: relative;
  width: 100%;
  max-width: 440px;
}

.login-panel {
  position: relative;
  z-index: 1;
  width: 100%;
  padding: 34px 36px 24px;
  border: 1px solid #d8ccb6;
  border-radius: 5px;
  background: linear-gradient(180deg, #fdfbf6 0%, #fbf7ee 100%);
  box-shadow:
    0 34px 78px -42px rgba(42, 38, 28, 0.52),
    0 10px 24px -16px rgba(42, 38, 28, 0.18);
}

/* 深绿书脊式顶条 */
.login-panel::before {
  content: '';
  position: absolute;
  left: 0;
  right: 0;
  top: 0;
  height: 6px;
  border-radius: 4px 4px 0 0;
  background: linear-gradient(90deg, #243a31 0%, #2f4a3f 55%, #3c5a4c 100%);
}

.brand {
  display: flex;
  align-items: center;
  gap: 13px;
  padding-bottom: 15px;
  border-bottom: 1px dashed #cfc2aa;
}

.brand-mark {
  width: 48px;
  height: 48px;
  flex: none;
}

.brand-mark svg {
  display: block;
  width: 100%;
  height: 100%;
}

.brand-copy {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.brand-name {
  font-family: var(--serif);
  font-size: 21px;
  font-weight: 800;
  line-height: 1.15;
  letter-spacing: 0.14em;
  color: var(--ink);
}

.brand-sub {
  margin-top: 5px;
  font-size: 11.5px;
  font-weight: 600;
  line-height: 1.2;
  color: var(--ink-soft);
  letter-spacing: 0.14em;
}

.reader-id {
  margin-left: auto;
  padding-left: 10px;
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 3px;
  text-align: right;
  white-space: nowrap;
}

.reader-id-en {
  font-family: Georgia, 'Times New Roman', serif;
  font-size: 9px;
  font-weight: 700;
  line-height: 1;
  letter-spacing: 0.18em;
  color: var(--brass);
}

.reader-id-cn {
  font-family: var(--serif);
  font-size: 10.5px;
  font-weight: 600;
  line-height: 1.2;
  letter-spacing: 0.05em;
  color: #5e6259;
}

.welcome {
  position: relative;
  margin-top: 20px;
  margin-bottom: 16px;
  padding-right: 72px;
}

.welcome h1 {
  margin: 0;
  font-family: var(--serif);
  font-size: 28px;
  font-weight: 800;
  line-height: 1.22;
  letter-spacing: 0.04em;
  color: var(--ink);
}

.welcome p {
  margin: 7px 0 0;
  font-size: 13px;
  line-height: 1.65;
  color: var(--ink-soft);
  letter-spacing: 0.01em;
}

/* 猫爪借阅章 */
.paw-stamp {
  position: absolute;
  right: 2px;
  top: -4px;
  width: 58px;
  height: 58px;
  color: #9a4b45;
  opacity: 0.58;
  transform: rotate(-9deg);
  pointer-events: none;
}

.login-form :deep(.el-form-item) {
  margin-bottom: 14px;
}

.login-form :deep(.el-form-item__label) {
  padding: 0 0 6px;
  height: auto;
  line-height: 1.2;
  font-family: var(--serif);
  font-size: 12.5px;
  font-weight: 700;
  letter-spacing: 0.1em;
  color: #333b35;
}

.login-form :deep(.el-input) {
  --el-input-height: 48px;
  --el-input-border-color: transparent;
  --el-input-hover-border-color: transparent;
  --el-input-focus-border-color: transparent;
  font-size: 14.5px;
}

.login-form :deep(.el-input__wrapper) {
  height: 48px;
  padding: 0 13px;
  border-radius: 3px;
  background: #f6f1e7;
  box-shadow: 0 0 0 1px #d8cebd inset;
  transition:
    background-color 0.2s ease,
    box-shadow 0.2s ease;
}

.login-form :deep(.el-input__wrapper:hover) {
  background: #f2ecdf;
}

.login-form :deep(.el-input__wrapper.is-focus) {
  background: #fcfaf4;
  box-shadow:
    0 0 0 1.5px var(--berry) inset,
    0 0 0 3px rgba(47, 74, 63, 0.13);
}

.login-form :deep(.el-input__inner) {
  color: var(--ink);
  font-family: var(--serif);
  font-weight: 600;
  caret-color: var(--berry);
}

.login-form :deep(.el-input__inner::placeholder) {
  color: #66645a;
  font-weight: 500;
  opacity: 1;
}

.login-form :deep(.el-input__inner::selection) {
  background: rgba(47, 74, 63, 0.18);
  color: var(--ink);
}

.login-form :deep(.el-input__prefix-inner) {
  color: #6f6f62;
}

.login-form :deep(.el-input__suffix-inner) {
  color: #6f6f62;
}

.field-icon {
  width: 18px;
  height: 18px;
  margin-right: 6px;
  stroke: currentColor;
  stroke-width: 1.6;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.submit-btn {
  position: relative;
  width: 100%;
  height: 50px;
  margin-top: 6px;
  padding: 0 24px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  border: 0;
  border-radius: 3px;
  background: var(--berry);
  color: #fbf8f1;
  font-family: var(--serif);
  font-size: 15px;
  font-weight: 700;
  letter-spacing: 0.3em;
  text-indent: 0.3em;
  cursor: pointer;
  box-shadow: 0 12px 22px -14px rgba(36, 58, 49, 0.85);
  transition:
    transform 0.2s cubic-bezier(0.22, 1, 0.36, 1),
    background-color 0.2s ease,
    box-shadow 0.2s ease;
}

.submit-btn:hover:not(:disabled) {
  background: var(--berry-deep);
  transform: translateY(-1px);
  box-shadow: 0 16px 26px -15px rgba(36, 58, 49, 0.9);
}

.submit-btn:active:not(:disabled) {
  transform: translateY(0);
  box-shadow: 0 6px 14px -10px rgba(36, 58, 49, 0.8);
}

.submit-btn:focus-visible {
  outline: 2px solid var(--berry-deep);
  outline-offset: 3px;
}

.submit-btn:disabled {
  cursor: not-allowed;
  opacity: 0.72;
}

.btn-arrow {
  width: 18px;
  height: 18px;
  stroke: currentColor;
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
  transition: transform 0.22s cubic-bezier(0.22, 1, 0.36, 1);
}

.submit-btn:hover:not(:disabled) .btn-arrow {
  transform: translateX(3px);
}

.btn-spinner {
  width: 17px;
  height: 17px;
  border: 2.5px solid rgba(255, 253, 248, 0.38);
  border-top-color: #fffdf8;
  border-radius: 50%;
  animation: spin 0.75s linear infinite;
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}

.foot-note {
  margin-top: 14px;
  padding: 10px 0 0;
  display: flex;
  align-items: center;
  gap: 7px;
  border-top: 1px dashed #d4c8b3;
  color: var(--ink-soft);
  font-size: 12px;
  line-height: 1.5;
}

.foot-icon {
  width: 15px;
  height: 15px;
  flex: none;
  stroke: currentColor;
  stroke-width: 1.6;
  stroke-linecap: round;
  stroke-linejoin: round;
}

.foot-note p {
  margin: 0;
}

.help-line {
  display: inline-flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 5px;
}

.pwd-token {
  padding: 1px 5px;
  border: 1px solid #dcd1bd;
  border-radius: 3px;
  background: #fbf8f1;
  color: #3a3f38;
  font-family: 'SFMono-Regular', Consolas, 'Liberation Mono', monospace;
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.01em;
  white-space: nowrap;
}

/* 教师注册：降级为卡片底部右侧文字链 */
.reg-row {
  display: flex;
  justify-content: flex-end;
  margin-top: 8px;
}

.reg-link {
  width: auto;
  margin: 0;
  padding: 4px 2px;
  display: inline-flex;
  align-items: center;
  justify-content: flex-end;
  gap: 4px;
  border: 0;
  border-radius: 0;
  background: transparent;
  color: #6b6d62;
  font-family: var(--serif);
  font-size: 12px;
  font-weight: 500;
  letter-spacing: 0.03em;
  cursor: pointer;
  transition: color 0.2s ease;
}

.reg-link strong {
  padding-bottom: 1px;
  border-bottom: 1px solid rgba(122, 48, 56, 0.34);
  color: var(--oxblood);
  font-weight: 700;
  transition: border-color 0.2s ease;
}

.reg-link svg {
  width: 14px;
  height: 14px;
  color: var(--oxblood);
  stroke: currentColor;
  stroke-width: 1.8;
  stroke-linecap: round;
  stroke-linejoin: round;
  transition: transform 0.2s cubic-bezier(0.22, 1, 0.36, 1);
}

.reg-link:hover {
  color: #39423c;
}

.reg-link:hover strong {
  border-color: var(--oxblood);
}

.reg-link:hover svg {
  transform: translateX(3px);
}

.reg-link:focus-visible {
  outline: 2px solid var(--berry-deep);
  outline-offset: 2px;
}

.accounts {
  margin-top: 16px;
  padding: 13px;
  border: 1px dashed #d4c5b3;
  border-radius: 14px;
  background: #faf5eb;
}

.accounts-title {
  display: block;
  font-size: 12px;
  font-weight: 600;
  color: var(--ink-soft);
}

.account-btns {
  display: flex;
  gap: 8px;
  margin-top: 9px;
}

.account-btn {
  flex: 1;
  height: 34px;
  border: 1.5px solid transparent;
  border-radius: 9px;
  font-family: inherit;
  font-size: 12px;
  font-weight: 700;
  cursor: pointer;
  transition:
    background-color 0.18s ease,
    transform 0.18s ease;
}

.account-btn:hover {
  transform: translateY(-1px);
}

.account-btn:focus-visible {
  outline: 2px solid var(--ink);
  outline-offset: 2px;
}

.account-btn--admin {
  background: #fbe3e8;
  border-color: #efbdc7;
  color: #9f3149;
}

.account-btn--teacher {
  background: #fbf0cf;
  border-color: #ead393;
  color: #755716;
}

.account-btn--student {
  background: #e1eff1;
  border-color: #bcd9dd;
  color: #2f5a60;
}

.reg-tip {
  font-size: 12px;
  line-height: 1.6;
  color: #6b6057;
}

:global(.login-reg-dialog) {
  --el-color-primary: #2f4a3f;
  border-radius: 6px;
  overflow: hidden;
  box-shadow: 0 30px 60px -28px rgba(42, 38, 28, 0.45);
}

:global(.login-reg-dialog .el-dialog__title) {
  font-family: var(--serif);
  font-weight: 700;
  letter-spacing: 0.06em;
  color: #232a26;
}

:global(.login-reg-dialog .el-dialog__footer) {
  padding-top: 6px;
}

:global(.login-reg-dialog .el-button) {
  border-radius: 3px;
  font-family: var(--serif);
  font-weight: 600;
  letter-spacing: 0.06em;
}

/* —— 响应式 —— */
@media (max-width: 1220px) {
  .login-shell {
    max-width: 1080px;
    padding: 36px 30px;
    grid-template-columns: minmax(0, 1fr) 400px;
    gap: 36px;
  }

  .auth-column,
  .auth-stack {
    max-width: 400px;
  }

  .login-panel {
    padding: 30px 30px 22px;
  }
}

@media (max-width: 900px) {
  .login-page::before {
    inset: 12px;
  }

  .login-page::after {
    inset: 16px;
  }

  .login-shell {
    max-width: 600px;
    min-height: 100%;
    padding: 32px 22px 38px;
    grid-template-columns: minmax(0, 1fr);
    gap: 26px;
    justify-content: stretch;
  }

  .story-column {
    width: 100%;
    max-width: 520px;
    margin: 0 auto;
  }

  .scene-frame {
    padding: 9px 9px 0;
  }

  .scene-viewport {
    aspect-ratio: 4 / 3;
  }

  .scene-square {
    top: -11%;
  }

  .bubble--left {
    top: 15%;
  }

  .bubble--right {
    top: 13%;
  }

  .hint-pill {
    display: none;
  }

  .plate-caption {
    padding: 9px 2px 10px;
    font-size: 11.5px;
  }

  .auth-column {
    width: 100%;
    max-width: 404px;
    margin: 0 auto;
  }
}

@media (max-width: 520px) {
  .login-page::before {
    inset: 9px;
  }

  .login-page::after {
    inset: 12px;
  }

  .login-shell {
    padding: 26px 16px 30px;
    gap: 22px;
  }

  .scene-frame {
    padding: 7px 7px 0;
  }

  .login-panel {
    padding: 26px 20px 20px;
  }

  .brand {
    gap: 11px;
    padding-bottom: 13px;
  }

  .brand-mark {
    width: 44px;
    height: 44px;
  }

  .brand-name {
    font-size: 19px;
  }

  .welcome {
    margin-top: 16px;
    margin-bottom: 14px;
  }

  .welcome h1 {
    font-size: 25px;
  }

  .welcome p {
    font-size: 12.5px;
  }

  .login-form :deep(.el-form-item) {
    margin-bottom: 12px;
  }

  .login-form :deep(.el-input__wrapper) {
    height: 46px;
  }

  .submit-btn {
    height: 48px;
    font-size: 14.5px;
  }

  .foot-note {
    margin-top: 14px;
    padding: 10px 0 0;
    font-size: 11.5px;
  }

  .reg-link {
    margin-top: 10px;
  }
}

@media (hover: none), (pointer: coarse) {
  .hint-pill {
    display: none;
  }
}

@media (prefers-reduced-motion: reduce) {
  .cat-eye,
  .cat-eye::before,
  .twinkle,
  .hint-pill svg,
  .spark,
  .btn-spinner {
    animation: none !important;
  }

  .spark {
    display: none;
  }

  .eye-iris,
  .cat-bubble,
  .btn-arrow,
  .submit-btn,
  .reg-link svg {
    transition: none !important;
  }
}
</style>