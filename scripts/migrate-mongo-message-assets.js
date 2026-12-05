// mongosh 脚本：将历史消息资源地址转换为 bucket/objectKey，默认只预览。
// 配置和执行方法见 scripts/README.md。
const bucket = process.env.MONGO_ASSET_BUCKET || 'novartc';
const apply = process.env.MONGO_ASSET_APPLY === '1';
const origins = (process.env.MONGO_ASSET_ORIGINS || '').split(',').map(s => s.trim().replace(/\/$/, '')).filter(Boolean);
if (!/^[a-z0-9][a-z0-9.-]*$/.test(bucket)) throw new Error('MONGO_ASSET_BUCKET 无效');
for (const origin of origins) {
    if (!/^https?:\/\/[^/]+$/i.test(origin)) throw new Error('MONGO_ASSET_ORIGINS 必须是逗号分隔的 HTTP(S) origin');
}

const fields = ['imageUrl', 'fileUrl', 'videoUrl', 'audioUrl'];
let scanned = 0, changed = 0, modified = 0, conflicts = 0, skipped = 0;
function convert(value, id, field) {
    if (typeof value !== 'string' || !value) return value;
    let path = value;
    if (/^https?:\/\//i.test(value)) {
        const origin = origins.find(item => value.startsWith(item + '/'));
        if (!origin) { print(`跳过未配置来源: ${id} ${field} ${value}`); skipped++; return value; }
        path = value.slice(origin.length + 1);
        if (!path.startsWith(bucket + '/') || /[?#]/.test(path)) {
            print(`跳过非目标桶或带查询参数的地址: ${id} ${field} ${value}`); skipped++; return value;
        }
    } else {
        path = path.replace(/^\/+/, '');
        if (!path.startsWith(bucket + '/') && !/^(avatar|image|file|video|audio)\//.test(path)) {
            print(`跳过无法识别的地址: ${id} ${field} ${value}`); skipped++; return value;
        }
    }
    if (!path.startsWith(bucket + '/')) path = bucket + '/' + path;
    return path;
}

const collection = db.getCollection('message');
collection.find({}, { sender_avatar_url: 1, content_json: 1 }).forEach(doc => {
    scanned++;
    const updates = {};
    const avatar = convert(doc.sender_avatar_url, doc._id, 'sender_avatar_url');
    if (avatar !== doc.sender_avatar_url) updates.sender_avatar_url = avatar;
    if (typeof doc.content_json === 'string' && doc.content_json) {
        try {
            const content = JSON.parse(doc.content_json);
            if (content && typeof content === 'object' && !Array.isArray(content)) {
                let contentChanged = false;
                for (const field of fields) {
                    const result = convert(content[field], doc._id, field);
                    if (result !== content[field]) { content[field] = result; contentChanged = true; }
                }
                if (contentChanged) updates.content_json = JSON.stringify(content);
            }
        } catch (error) { print(`跳过无效 JSON: ${doc._id}`); skipped++; }
    }
    if (!Object.keys(updates).length) return;
    changed++;
    print(`${apply ? '更新' : '预览'} ${doc._id}: ${JSON.stringify(updates)}`);
    if (apply) {
        const filter = { _id: doc._id };
        for (const key of Object.keys(updates)) filter[key] = doc[key];
        const result = collection.updateOne(filter, { $set: updates });
        if (result.matchedCount === 0) { conflicts++; print(`并发修改，跳过: ${doc._id}`); }
        else modified += result.modifiedCount;
    }
});
print(`完成: 数据库=${db.getName()} 扫描=${scanned} 待处理=${changed} 已更新=${modified} 冲突=${conflicts} 跳过字段=${skipped} 模式=${apply ? '写入' : '预览'}`);
