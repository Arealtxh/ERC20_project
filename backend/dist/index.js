"use strict";
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
const express_1 = __importDefault(require("express"));
const cors_1 = __importDefault(require("cors"));
const viem_1 = require("viem");
const chains_1 = require("viem/chains");
const sqlite3_1 = __importDefault(require("sqlite3"));
const sqlite_1 = require("sqlite");
const app = (0, express_1.default)();
app.use((0, cors_1.default)());
app.use(express_1.default.json());
// 配置viem客户端
const client = (0, viem_1.createPublicClient)({
    chain: chains_1.mainnet, // 根据需要修改为对应的链
    transport: (0, viem_1.http)('YOUR_RPC_URL') // 替换为实际的RPC URL
});
// 数据库初始化
let db;
async function initDatabase() {
    db = await (0, sqlite_1.open)({
        filename: './transfers.db',
        driver: sqlite3_1.default.Database
    });
    await db.exec(`
    CREATE TABLE IF NOT EXISTS transfers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tx_hash TEXT NOT NULL,
      block_number INTEGER NOT NULL,
      from_address TEXT NOT NULL,
      to_address TEXT NOT NULL,
      value TEXT NOT NULL,
      timestamp INTEGER NOT NULL,
      token_address TEXT NOT NULL
    )
  `);
}
// ERC20 Transfer事件ABI
const transferEventAbi = (0, viem_1.parseAbiItem)('event Transfer(address indexed from, address indexed to, uint256 value)');
// 索引转账记录
async function indexTransfers(tokenAddress, fromBlock, toBlock) {
    try {
        const logs = await client.getLogs({
            address: tokenAddress,
            event: transferEventAbi,
            fromBlock,
            toBlock
        });
        for (const log of logs) {
            const { from, to, value } = log.args;
            // 添加类型检查确保value存在
            if (!from || !to || !value) {
                console.warn('Skipping log with missing args:', log);
                continue;
            }
            const block = await client.getBlock({ blockNumber: log.blockNumber });
            await db.run('INSERT OR IGNORE INTO transfers (tx_hash, block_number, from_address, to_address, value, timestamp, token_address) VALUES (?, ?, ?, ?, ?, ?, ?)', [log.transactionHash, Number(log.blockNumber), from, to, value.toString(), Number(block.timestamp), tokenAddress]);
        }
        console.log(`Indexed ${logs.length} transfers from block ${fromBlock} to ${toBlock}`);
    }
    catch (error) {
        console.error('Error indexing transfers:', error);
    }
}
// API路由：获取地址的转账记录
app.get('/api/transfers/:address', async (req, res) => {
    try {
        const { address } = req.params;
        const { page = 1, limit = 20 } = req.query;
        const offset = (Number(page) - 1) * Number(limit);
        const transfers = await db.all(`SELECT * FROM transfers 
       WHERE from_address = ? OR to_address = ? 
       ORDER BY block_number DESC 
       LIMIT ? OFFSET ?`, [address, address, Number(limit), offset]);
        const total = await db.get('SELECT COUNT(*) as count FROM transfers WHERE from_address = ? OR to_address = ?', [address, address]);
        res.json({
            transfers,
            pagination: {
                page: Number(page),
                limit: Number(limit),
                total: total.count
            }
        });
    }
    catch (error) {
        console.error('Error fetching transfers:', error);
        res.status(500).json({ error: 'Internal server error' });
    }
});
// 启动索引服务
async function startIndexing() {
    const TOKEN_ADDRESS = 'YOUR_TOKEN_ADDRESS'; // 替换为实际的代币地址
    let lastBlock = BigInt(0);
    // 获取最新的区块号
    const latestBlock = await client.getBlockNumber();
    // 定期索引新的转账
    setInterval(async () => {
        try {
            const currentBlock = await client.getBlockNumber();
            if (currentBlock > lastBlock) {
                await indexTransfers(TOKEN_ADDRESS, lastBlock + BigInt(1), currentBlock);
                lastBlock = currentBlock;
            }
        }
        catch (error) {
            console.error('Error in indexing loop:', error);
        }
    }, 10000); // 每10秒检查一次
}
async function main() {
    await initDatabase();
    await startIndexing();
    const PORT = process.env.PORT || 3001;
    app.listen(PORT, () => {
        console.log(`Server running on port ${PORT}`);
    });
}
main().catch(console.error);
//# sourceMappingURL=index.js.map