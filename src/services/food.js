const appId = "__JIASHI_APP_ID__";
const root = "/api/kes/__JIASHI_APP_CODE__/system/jiashi/";

export async function api(path, data) {
  const user = JSON.parse(localStorage.getItem(`${appId}-userInfo`) || "{}");
  if (!user.token) throw new Error("登录状态已失效，请重新登录");
  const response = await fetch(root + path, {
    method: data ? "POST" : "GET",
    headers: { "kes-token": user.token, "Content-Type": "application/json" },
    ...(data ? { body: JSON.stringify(data) } : {}),
  });
  const result = await response.json();
  if (!result.success || String(result.code) !== "200")
    throw new Error(result.message || "请求失败");
  return result.data?.result;
}
