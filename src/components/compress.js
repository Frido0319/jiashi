export async function compress(f) {
  if (
    !["image/jpeg", "image/png", "image/webp"].includes(f.type) ||
    f.size > 8 * 1024 * 1024
  )
    throw Error("请选择 8 MB 以内的 JPG、PNG 或 WebP 图片");
  const img = await createImageBitmap(f),
    cv = document.createElement("canvas"),
    scale = Math.min(1, 640 / Math.max(img.width, img.height));
  cv.width = Math.max(1, Math.round(img.width * scale));
  cv.height = Math.max(1, Math.round(img.height * scale));
  const c = cv.getContext("2d");
  c.fillStyle = "white";
  c.fillRect(0, 0, cv.width, cv.height);
  c.drawImage(img, 0, 0, cv.width, cv.height);
  img.close();
  let data;
  for (const q of [0.84, 0.7, 0.55, 0.4, 0.26]) {
    data = cv.toDataURL("image/jpeg", q);
    if (data.length <= 84000) break;
  }
  if (data.length > 84000) throw Error("图片压缩后仍太大，请换一张较小的图");
  return data;
}
