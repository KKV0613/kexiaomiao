import { ref } from 'vue'

/**
 * 沉浸式考场锁（学生端）：
 * - 进入答题页开始作答后上锁，路由守卫拦截任何离开跳转（菜单 / 返回 / 改地址）；
 * - 锁状态写入 sessionStorage：即使刷新或关掉标签页重开，也会被带回考场继续答题（已答内容服务端实时保存）；
 * - 只有交卷成功（手动或倒计时自动交卷）才解锁放行。
 */
const LOCK_KEY = 'kxm_exam_lock_path'

function readLock(): string {
  try {
    return sessionStorage.getItem(LOCK_KEY) || ''
  } catch {
    return ''
  }
}

export const examLockPath = ref<string>(readLock())
export const examLocked = ref<boolean>(!!examLockPath.value)

export function lockExam(path: string) {
  examLockPath.value = path
  examLocked.value = true
  try {
    sessionStorage.setItem(LOCK_KEY, path)
  } catch {
    /* 隐私模式下忽略 */
  }
}

export function unlockExam() {
  examLocked.value = false
  examLockPath.value = ''
  try {
    sessionStorage.removeItem(LOCK_KEY)
  } catch {
    /* ignore */
  }
}