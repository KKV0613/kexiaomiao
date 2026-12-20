import axios from 'axios'
import { ElMessage } from 'element-plus'
import router from '../router'

export interface ApiResult<T> {
  code: number
  msg: string
  data: T
}

const request = axios.create({
  baseURL: '/api',
  timeout: 20000
})

request.interceptors.request.use((config) => {
  const token = localStorage.getItem('kxm_token')
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

// 并发的多个请求同时 401 时只提示/跳转一次，避免堆叠多条「登录已过期」
let last401At = 0
const AUTH_EXPIRED_DEDUPE_MS = 1500

request.interceptors.response.use(
  (response) => {
    const body = response.data as ApiResult<unknown>
    if (body && typeof body.code === 'number' && body.code !== 200) {
      ElMessage.error(body.msg || '请求失败')
      return Promise.reject(new Error(body.msg))
    }
    return response
  },
  (error) => {
    const status = error?.response?.status
    if (status === 401) {
      localStorage.removeItem('kxm_token')
      const now = Date.now()
      if (now - last401At > AUTH_EXPIRED_DEDUPE_MS) {
        last401At = now
        ElMessage.warning('登录已过期，请重新登录')
        router.replace('/login')
      }
    } else {
      ElMessage.error(error?.response?.data?.msg || error.message || '网络异常')
    }
    return Promise.reject(error)
  }
)

export default request