<script setup>
import { compress } from "./compress";
import Admission from "./Admission.vue";
import StorePortal from "./StorePortal.vue";
import { ref, computed, watch, onMounted } from "vue";
const props = defineProps([
  "owner",
  "shops",
  "send",
  "media",
  "frame",
  "refresh",
]);
const emit = defineEmits(["edit", "remove", "tell", "detail"]);
const replies = ref([]);
const tab = ref("平台概览"),
  busy = ref(false),
  stats = ref({}),
  queue = ref([]),
  status = ref("pending"),
  reason = ref({});
const term = ref(""),
  page = ref(1),
  from = ref(""),
  to = ref(""),
  form = ref(null),
  target = ref(null),
  menu = ref([]),
  error = ref(""),
  loading = ref(false);
const labels = { pending: "待审核", approved: "已通过", rejected: "已退回" };
const filtered = computed(() =>
  props.shops.filter((s) =>
    [s.name, s.kind, s.area, ...s.dishes]
      .join(" ")
      .toLowerCase()
      .includes(term.value.trim().toLowerCase()),
  ),
);
const pages = computed(() =>
  Math.max(1, Math.ceil(filtered.value.length / 10)),
);
const selected = computed(() => props.shops.find((s) => s.id === target.value));
const items = computed(() =>
  queue.value.filter((x) => x.state === status.value),
);
const ratio = computed(() =>
  stats.value.closed
    ? Math.round((stats.value.won * 1000) / stats.value.closed) / 10 + "%"
    : "—",
);
watch(term, () => (page.value = 1));
watch(pages, (v) => (page.value = Math.min(page.value, v)));
let rev = 0;
async function load() {
  if (props.owner) return;
  const n = ++rev;
  try {
    const [v, q, repliesData] = await Promise.all([
      props.send({ op: "overview", from: from.value, to: to.value }),
      props.send({ op: "queue" }),
      props.send({ op: "replyQueue" }),
    ]);
    if (n === rev) {
      replies.value = repliesData.items;
      stats.value = v;
      queue.value = q.list;
    }
  } catch (e) {
    emit("tell", e.message);
  }
}
async function moderateReply(x, state) {
  try {
    await props.send({
      op: "replyReview",
      id: x.meal_id,
      revision: x.revision,
      version: x.version,
      state,
    });
    await load();
  } catch (e) {
    emit("tell", e.message);
  }
}
onMounted(load);
watch(() => props.shops, load);
function switchTo(t) {
  tab.value = t;
  load();
}
async function openMenu(s) {
  error.value = "";
  form.value = null;
  menu.value = [];
  target.value = s.id;
  loading.value = true;
  try {
    const data = await props.send({ op: "menu", id: s.id });
    if (target.value === s.id) menu.value = data.items;
  } catch (e) {
    target.value = null;
    emit("tell", e.message);
  } finally {
    loading.value = false;
  }
}
function editDish(x) {
  error.value = "";
  form.value = x
    ? { ...x }
    : {
        pos: [1, 2, 3].find((i) => !menu.value.some((v) => v.pos === i)),
        revision: 0,
        name: "",
        price: "",
        unit: "份",
      };
}
async function upload(e) {
  const f = e.target.files?.[0];
  if (!f) return;
  error.value = "";
  loading.value = true;
  const cur = form.value;
  try {
    cur.photo = await compress(f);
  } catch (e) {
    error.value = e.message;
    e.target.value = "";
  } finally {
    loading.value = false;
  }
}
async function change(op, item) {
  if (busy.value || loading.value) return;
  if (op === "dishDelete" && !confirm("从本店删除「" + item.name + "」？"))
    return;
  if (op === "dishSave" && !item.name.trim()) {
    error.value = "请输入菜名";
    return;
  }
  busy.value = true;
  error.value = "";
  try {
    const shop = selected.value;
    await props.send({
      op,
      id: shop.id,
      pos: item.pos,
      revision: item.revision,
      ...(op === "dishSave"
        ? {
            name: item.name,
            unit: item.unit || null,
            price: item.price || null,
            photo: item.photo || null,
          }
        : {}),
    });
    await props.refresh();
    await openMenu(shop);
    emit("tell", op === "dishDelete" ? "菜品已删除" : "菜品已保存");
  } catch (e) {
    error.value = e.message;
  } finally {
    busy.value = false;
  }
}
async function moderate(x, state) {
  if (busy.value) return;
  if (state === "rejected" && !reason.value[x.id]?.trim())
    return emit("tell", "请填写退回原因");
  busy.value = true;
  try {
    await props.send({
      op: "moderate",
      id: x.id,
      version: x.version,
      state,
      reason: reason.value[x.id],
    });
    delete reason.value[x.id];
    await props.refresh();
    await load();
    emit("tell", labels[state]);
  } catch (e) {
    emit("tell", e.message);
    await load();
  } finally {
    busy.value = false;
  }
}
</script>
<template>
  <section class="ji-admin">
    <StorePortal
      :all-shops="shops"
      v-if="owner"
      :shop="shops.find((s) => s.id === owner)"
      :send="send"
      :refresh="refresh"
      @menu="openMenu"
      @detail="emit('detail', owner)"
      @tell="emit('tell', $event)"
    />
    <template v-else>
      <div class="row">
        <h1>管理中心</h1>
        <button @click="refresh()">刷新数据</button>
      </div>
      <div class="ja-numbers">
        <div
          v-for="(x, n) in {
            收录门店: stats.stores,
            菜品总数: stats.dishes,
            已录单价: stats.priced,
            待审短评: stats.pending,
          }"
          :key="n"
        >
          <small>{{ n }}</small
          ><strong>{{ x ?? "—" }}</strong>
        </div>
      </div>
      <div class="ja-tabs">
        <button
          v-for="n in ['平台概览', '入驻审核', '门店与菜品', '评价审核']"
          :class="{ dark: tab === n }"
          @click="switchTo(n)"
          :key="n"
        >
          {{ n }}
        </button>
      </div>
      <Admission
        v-if="tab === '入驻审核'"
        :admin="true"
        :shops="shops"
        :send="send"
        :refresh="refresh"
      />
      <article v-else-if="tab === '门店与菜品'">
        <div class="row ja-find">
          <input
            type="search"
            placeholder="搜索门店、菜品或商圈"
            v-model="term"
          /><small>共 {{ filtered.length }} 家</small
          ><button class="primary" @click="emit('edit', {})">新增门店</button>
        </div>
        <div
          v-for="s in filtered.slice(10 * (page - 1), 10 * page)"
          :key="s.id"
          class="ja-store"
        >
          <div>
            <strong>{{ s.name }}</strong
            ><small
              >{{ s.area }} · {{ s.kind }} ·
              {{ s.price ? "人均 ¥" + s.price : "人均待核" }}</small
            >
          </div>
          <div class="ja-ops">
            <button @click="openMenu(s)">
              菜品管理 <small>{{ s.dishes.length }}/3</small></button
            ><button @click="emit('edit', { ...s })">编辑</button
            ><button v-if="!s.src" @click="emit('remove', s.id)">删除</button>
          </div>
        </div>
        <p v-if="!filtered.length">没有匹配门店，请调整搜索词。</p>
        <div class="row ja-pages">
          <button :disabled="page <= 1" @click="page--">上一页</button
          ><small>第 {{ page }} / {{ pages }} 页</small
          ><button :disabled="page >= pages" @click="page++">下一页</button>
        </div>
      </article>
      <div v-else-if="tab === '评价审核'">
        <article v-for="x in replies" :key="x.meal_id">
          <strong>{{ x.name }} · 商家回复待审</strong>
          <p>学生短评　{{ x.note }}</p>
          <p>商家回复　{{ x.body }}</p>
          <button @click="moderateReply(x, 'approved')">通过回复</button
          ><button @click="moderateReply(x, 'rejected')">驳回回复</button>
        </article>
        <div class="ja-tabs">
          <button
            v-for="(text, k) in labels"
            :key="k"
            :class="{ selected: status === k }"
            @click="status = k"
          >
            {{ text }} · {{ queue.filter((x) => x.state === k).length }}
          </button>
        </div>
        <p>
          仅显示用户主动提交的短评和评分。通过后才会出现在门店详情和公开统计中。
        </p>
        <article v-if="!items.length">
          当前没有{{ labels[status] }}的短评。
        </article>
        <article v-for="x in items" :key="x.version" class="ja-review">
          <div class="row">
            <strong>{{ x.shop }}</strong
            ><b>{{ x.score }} / 5</b>
          </div>
          <small>提交于 {{ x.posted.slice(0, 16).replace("T", " ") }}</small>
          <p>{{ x.body }}</p>
          <div v-if="status === 'pending'" class="ja-ops">
            <input
              v-model="reason[x.id]"
              maxlength="160"
              placeholder="退回时填写原因"
            /><button :disabled="busy" @click="moderate(x, 'rejected')">
              退回</button
            ><button
              class="primary"
              :disabled="busy"
              @click="moderate(x, 'approved')"
            >
              通过审核
            </button>
          </div>
          <p v-if="x.reason">退回原因 · {{ x.reason }}</p>
        </article>
      </div>
      <div v-else class="ja-report">
        <form class="ja-ops" @submit.prevent="load">
          <input aria-label="统计开始日期" type="date" v-model="from" />至<input
            aria-label="统计结束日期"
            type="date"
            v-model="to"
          /><button class="dark">查询统计</button
          ><button
            type="button"
            @click="
              from = '';
              to = '';
              load();
            "
          >
            全部时间
          </button>
        </form>
        <p>
          按房间创建日和短评提交日筛选，含首尾两天。顶部库存和分类分布始终为当前全量。
        </p>
        <div class="ja-numbers">
          <div
            v-for="(v, k) in {
              选餐成功率: ratio,
              成功房间: stats.won,
              已结算: stats.closed,
              公开短评: stats.reviews,
            }"
            :key="k"
          >
            <small>{{ k }}</small
            ><strong>{{ v ?? "—" }}</strong>
          </div>
        </div>
        <article>
          <h3>多人选餐 · 月度趋势</h3>
          <p>
            有全员接受餐厅的房间数 ÷
            已结算房间数。排除投票中及已取消房间，所选时段已取消
            {{ stats.cancelled }} 间。
          </p>
          <p v-if="!stats.closed">暂无已结算房间，无法计算成功率。</p>
          <div v-for="v in stats.trend" class="ja-bar" :key="v[0]">
            <span>{{ v[0] }}</span>
            <div><i :style="{ width: (100 * v[2]) / v[1] + '%' }"></i></div>
            <b
              >{{ v[2] }} / {{ v[1] }} ·
              {{ Math.round((100 * v[2]) / v[1]) }}%</b
            >
          </div>
        </article>
        <div class="split">
          <article
            v-for="(title, key) in {
              hot: '热门餐厅 · 公开短评数前五',
              kinds: '门店分布 · 数量前六的分类',
            }"
            :key="key"
          >
            <h3>{{ title }}</h3>
            <p v-if="!stats[key]?.length">暂无数据</p>
            <div class="ja-bar" v-for="v in stats[key]" :key="v[0]">
              <span>{{ v[0] }}</span>
              <div>
                <i
                  :style="{ width: (100 * v[1]) / stats[key][0][1] + '%' }"
                ></i>
              </div>
              <b>{{ v[1] }}</b>
            </div>
          </article>
        </div>
      </div>
    </template>
    <div class="shade" v-if="selected" @click.self="!busy && (target = null)">
      <article class="modal" role="dialog" aria-label="菜品管理">
        <button class="exit" :disabled="busy" @click="target = null">
          关闭 ×</button
        ><small>菜品管理 · {{ menu.length }} / 3</small>
        <h2>{{ selected.name }}</h2>
        <p v-if="error" role="alert" class="ja-error">{{ error }}</p>
        <form
          v-if="form"
          @submit.prevent="change('dishSave', form)"
          class="ja-dish"
        >
          <label
            >菜名<input
              v-model="form.name"
              required
              maxlength="80"
              placeholder="菜品名称"
          /></label>
          <div class="split">
            <label
              >单价（元，可留空）<input
                type="number"
                step="0.01"
                min="0.01"
                max="9999999.99"
                placeholder="未核实请留空"
                v-model="form.price" /></label
            ><label
              >单位<input
                maxlength="12"
                placeholder="份、杯、个"
                :required="!!form.price"
                v-model="form.unit"
            /></label>
          </div>
          <label
            >上传自有或获授权的菜品图片<input
              type="file"
              accept="image/png,image/jpeg,image/webp"
              @change="upload" /></label
          ><small>不超过 8 MB，保存时压缩为缩略图。</small>
          <div v-if="form.photo" class="row">
            <img :src="form.photo" alt="菜品预览" /><button
              type="button"
              @click="form.photo = null"
            >
              移除图片
            </button>
          </div>
          <div class="ja-ops">
            <button
              type="button"
              @click="
                form = null;
                error = '';
              "
            >
              返回列表</button
            ><button class="primary" :disabled="busy || loading">
              保存菜品
            </button>
          </div>
        </form>
        <template v-else>
          <div v-for="x in menu" :key="x.pos" class="ja-store">
            <div>
              <img v-if="x.photo" :src="x.photo" alt="菜品图" /><strong>{{
                x.name
              }}</strong
              ><small
                >{{ x.price ? "¥" + x.price + " / " + x.unit : "单价待核" }} ·
                {{ x.origin }}</small
              >
            </div>
            <div class="ja-ops">
              <button @click="editDish(x)" :disabled="busy">编辑菜品</button
              ><button @click="change('dishDelete', x)" :disabled="busy">
                删除菜品
              </button>
            </div>
          </div>
          <p v-if="!menu.length && !loading">暂无菜品。</p>
          <p>每店保留三道代表菜。变更菜名后将停止显示原来不匹配的采集图。</p>
          <button
            class="primary"
            :disabled="busy || loading || menu.length >= 3"
            @click="editDish()"
          >
            新增菜品
          </button>
        </template>
      </article>
    </div>
  </section>
</template>
<style scoped>
.ji-admin .ja-numbers {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
  margin-bottom: 20px;
}
.ja-numbers > div {
  background: #fff;
  border: 1px solid #ebe3d8;
  padding: 18px;
  border-radius: 16px;
}
.ja-numbers > div:first-child {
  background: #183e33;
}
.ja-numbers > div:first-child * {
  color: #fff;
}
.ja-numbers strong {
  display: block;
  font-size: 27px;
  margin-top: 6px;
}
.ja-tabs,
.ja-ops {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
  align-items: center;
}
.ja-tabs {
  margin: 16px 0;
}
.ja-find input {
  width: min(55%, 390px);
}
.ja-ops input {
  min-width: 0;
}
.ja-store {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 15px 0;
  border-bottom: 1px solid #eee7de;
}
.ja-store > div:first-child {
  min-width: 0;
  flex: 1;
}
.ja-store small {
  display: block;
  margin-top: 5px;
}
.ja-store .ja-ops small {
  display: inline;
}
.ja-store button {
  padding: 7px 11px;
}
.ja-pages,
.ja-dish .ja-ops {
  margin-top: 18px;
}
.ji-admin .ja-error {
  color: #af3511;
}
.ji-admin img {
  width: 85px;
  height: 60px;
  object-fit: cover;
  border-radius: 10px;
  display: block;
  margin-bottom: 7px;
}
.ja-bar {
  display: grid;
  align-items: center;
  grid-template-columns: minmax(92px, 1fr) 1.2fr auto;
  gap: 12px;
  font-size: 13px;
  margin: 18px 0;
}
.ja-bar > div {
  height: 10px;
  background: #f3eee6;
  border-radius: 8px;
  overflow: hidden;
}
.ja-bar i {
  display: block;
  height: 100%;
  background: #237660;
  border-radius: 8px;
}
.ja-report .split i {
  background: #e6813f;
}
.ja-report article {
  min-width: 0;
}
.ja-review p {
  white-space: pre-wrap;
}
@media (max-width: 740px) {
  .ji-admin .ja-numbers {
    grid-template-columns: 1fr 1fr;
    gap: 8px;
  }
  .ja-numbers > div {
    padding: 12px;
  }
  .ja-store {
    flex-direction: column;
    align-items: start;
  }
  .ja-tabs button,
  .ja-ops button {
    padding: 8px;
    font-size: 13px;
  }
  .ja-find {
    flex-wrap: wrap;
  }
  .ja-find input {
    width: 100%;
  }
  .ji-admin article {
    padding: 14px;
  }
  .ja-bar {
    gap: 6px;
  }
  .ja-report .split {
    grid-template-columns: 1fr;
  }
  .ji-admin .ja-tabs {
    gap: 5px;
  }
  .ja-dish .split {
    grid-template-columns: 1fr;
    gap: 0;
  }
}
</style>
