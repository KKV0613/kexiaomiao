<template>
  <div class="forbidden">
    <el-result icon="warning" title="403" sub-title="当前角色无权访问这个页面">
      <template #extra>
        <el-button type="primary" @click="$router.replace('/dashboard')">回到工作台</el-button>
      </template>
    </el-result>
  </div>
</template>

<style scoped>
.forbidden {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 70vh;
}
</style>