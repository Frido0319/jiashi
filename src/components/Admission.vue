<script setup>
import { ref, computed, onMounted } from "vue";
import { compress } from "./compress";
const props = defineProps(["shops", "owner", "admin", "send", "refresh"]);
const busy = ref(false),
  error = ref(""),
  items = ref([]),
  filter = ref("pending"),
  reason = ref({}),
  ready = ref(false);
const types = {
  claim: "认领已有店铺",
  new: "新店入驻",
  change: "门店资料变更",
};
const states = {
  pending: "待审核",
  approved: "已通过",
  rejected: "已驳回",
  cancelled: "已撤回",
};
const available = computed(() => props.shops.filter((s) => !s.taken));
const pending = computed(() => items.value.some((a) => a.state === "pending"));
const visible = computed(() =>
  items.value.filter((a) => !props.admin || a.state === filter.value),
);
const fields = ref({
  mode: props.owner ? "change" : "claim",
  target: props.owner || "",
  ...(props.owner
    ? Object.fromEntries(
        ["name", "addr", "area", "kind"].map((k) => [
          k,
          props.shops.find((s) => s.id === props.owner)?.[k],
        ]),
      )
    : { area: "", kind: "" }),
});
async function run(fn) {
  if (busy.value) return;
  busy.value = true;
  error.value = "";
  try {
    await fn();
  } catch (e) {
    error.value = e.message;
  } finally {
    busy.value = false;
  }
}
async function load() {
  items.value = (await props.send({ op: "applications" })).items;
  ready.value = true;
}
onMounted(() => run(load));
async function submit() {
  await run(async () => {
    const b = { ...fields.value, op: "apply" };
    if (b.mode === "new") delete b.target;
    await props.send(b);
    await load();
  });
}
function retry(a) {
  fields.value = {
    ...a.details,
    target: a.target || "",
    mode: a.mode,
    contact: a.contact,
    phone: a.phone,
    note: a.note,
  };
  window.scrollTo(0, 0);
}
function decide(a, state) {
  if (
    state === "approved" &&
    !window.confirm(
      "确认通过「" + a.details.name + "」的申请？审批将立即生效。",
    )
  )
    return;
  run(async () => {
    await props.send({
      op: "decide",
      id: a.id,
      state,
      reason: reason.value[a.id],
    });
    await load();
    await props.refresh();
  });
}
function photo(e) {
  const file = e.target.files[0];
  if (!file) return;
  run(async () => {
    fields.value.cover = await compress(file);
  });
  e.target.value = "";
}
</script>
<template>
  <section class="admit">
    <div class="row">
      <h2>
        {{ admin ? "入驻与变更审核" : owner ? "门店资料变更" : "商家入驻" }}
      </h2>
      <button
        :disabled="busy"
        @click="
          run(async () => {
            await load();
            await refresh();
          })
        "
      >
        刷新进度
      </button>
    </div>
    <p v-if="error" role="alert">{{ error }}</p>
    <div v-if="admin" class="actions">
      <button
        v-for="(text, k) in states"
        :key="k"
        :class="{ dark: filter === k }"
        @click="filter = k"
      >
        {{ text }} · {{ items.filter((a) => a.state === k).length }}
      </button>
    </div>
    <article
      v-if="
        ready &&
        !admin &&
        !pending &&
        (owner || !items.some((a) => a.state === 'approved'))
      "
    >
      <form @submit.prevent="submit">
        <template v-if="!owner">
          <div class="actions">
            <button
              v-for="m in ['claim', 'new']"
              :key="m"
              type="button"
              :class="{ dark: fields.mode === m }"
              @click="fields.mode = m"
            >
              {{ types[m] }}
            </button>
          </div>
          <p>
            通过后，此账号将仅用于经营一家店铺。个人记录会保留。演示请填写模拟资料。
          </p>
        </template>
        <label v-if="fields.mode === 'claim'"
          >选择未绑定的门店<select required v-model="fields.target">
            <option disabled value="">请选择店铺</option>
            <option v-for="s in available" :key="s.id" :value="s.id">
              {{ s.name }}
            </option></select
          ><small>{{
            available.find((s) => s.id === fields.target)?.addr
          }}</small></label
        >
        <template v-else>
          <label
            >店铺名称<input required maxlength="100" v-model.trim="fields.name"
          /></label>
          <div class="pair">
            <label
              v-for="(title, k) in { kind: '主营分类', area: '所在商圈' }"
              :key="k"
              >{{ title
              }}<select required v-model="fields[k]">
                <option value="" disabled>请选择</option>
                <option
                  v-for="s in [...new Set(shops.map((x) => x[k]))]"
                  :key="s"
                >
                  {{ s }}
                </option>
              </select></label
            >
          </div>
          <label
            >详细地址<input required maxlength="160" v-model.trim="fields.addr"
          /></label>
          <template v-if="fields.mode === 'new'">
            <div class="pair">
              <label
                >营业时间<input
                  required
                  maxlength="100"
                  v-model.trim="fields.hours"
                  placeholder="10:00–21:00" /></label
              ><label
                >人均消费（元）<input
                  required
                  type="number"
                  min="0.01"
                  max="999999.99"
                  step="0.01"
                  v-model="fields.price"
              /></label>
            </div>
            <label
              >店铺照片 · 仅上传有权使用的照片<input
                type="file"
                :required="!fields.cover"
                accept="image/jpeg,image/png,image/webp"
                @change="photo"
            /></label>
            <img
              v-if="fields.cover"
              :src="fields.cover"
              alt="封面预览"
            /> </template
        ></template>
        <div class="pair">
          <label
            >联系人<input
              required
              maxlength="40"
              v-model.trim="fields.contact" /></label
          ><label
            >手机号码<input
              required
              type="tel"
              pattern="1[0-9]{10}"
              maxlength="11"
              v-model.trim="fields.phone"
          /></label>
        </div>
        <label
          >申请说明<textarea
            required
            rows="3"
            maxlength="300"
            placeholder="说明与门店的关系或本次变更原因"
            v-model.trim="fields.note"
          ></textarea>
        </label>
        <button class="primary" :disabled="busy">提交审核</button>
      </form>
    </article>
    <h3 v-if="!admin && items.length">申请记录</h3>
    <article v-if="admin && ready && !visible.length">
      暂无{{ states[filter] }}的申请。
    </article>
    <article v-for="a in visible" :key="a.id">
      <div class="row">
        <small
          >{{ types[a.mode] }} · #{{ a.id }} ·
          {{ new Date(a.submitted).toLocaleString() }}</small
        ><strong>{{ states[a.state] }}</strong>
      </div>
      <h3>{{ a.details.name }}</h3>
      <p v-if="a.mode === 'change'">
        原资料　{{ a.original.name }} · {{ a.original.kind }} ·
        {{ a.original.area }} · {{ a.original.addr }}
      </p>
      <p>{{ a.details.kind }} · {{ a.details.area }} · {{ a.details.addr }}</p>
      <template v-if="a.mode === 'new'"
        ><p>{{ a.details.hours }} · 人均 ¥{{ a.details.price }}</p>
        <img :src="a.details.cover" alt="待核对店铺照片"
      /></template>
      <p>{{ a.label }} · {{ a.contact }} · {{ a.phone }}</p>
      <p>{{ a.note }}</p>
      <p v-if="a.reason">驳回原因　{{ a.reason }}</p>
      <template v-if="a.state === 'pending'">
        <template v-if="admin">
          <label
            >驳回原因<input
              maxlength="200"
              placeholder="驳回时必填"
              v-model.trim="reason[a.id]"
          /></label>
          <div class="actions">
            <button
              class="primary"
              :disabled="busy"
              @click="decide(a, 'approved')"
            >
              审核通过</button
            ><button
              :disabled="busy || !reason[a.id]"
              @click="decide(a, 'rejected')"
            >
              驳回
            </button>
          </div></template
        >
        <button v-else :disabled="busy" @click="decide(a, 'cancelled')">
          撤回申请
        </button>
      </template>
      <button
        v-else-if="
          !admin &&
          !pending &&
          a === items[0] &&
          a.state !== 'approved' &&
          (!owner || a.mode === 'change')
        "
        @click="retry(a)"
      >
        修改并重新申请
      </button>
    </article>
  </section>
</template>
<style scoped>
.admit {
  max-width: 760px;
  margin: 20px auto;
  overflow-wrap: anywhere;
}
.admit label {
  display: grid;
  gap: 6px;
  margin: 16px 0;
  min-width: 0;
  font-weight: 600;
}
.admit :is(input, select, textarea) {
  width: 100%;
  min-width: 0;
  max-width: 100%;
  box-sizing: border-box;
}
.admit textarea {
  font: inherit;
  padding: 12px;
  border: 1px solid #deded4;
  border-radius: 12px;
  resize: vertical;
}
.admit .pair {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 16px;
}
.admit img {
  max-width: 100%;
  max-height: 180px;
  border-radius: 14px;
}
.admit .actions {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}
.admit [role="alert"],
.admit strong {
  color: var(--orange);
}
@media (max-width: 560px) {
  .admit .pair {
    display: block;
  }
}
</style>
