import express from 'express';
import cors from 'cors';
import { createPublicClient, http, parseAbiItem } from 'viem';
import { localhost } from 'viem/chains'; // 改为本地链
import sqlite3 from 'sqlite3';
import { open } from 'sqlite';

const app = express();
app.use(cors());
app.use(express.json());

// 配置viem客户端 - 使用本地链
const client = createPublicClient({
  chain: localhost, // 使用本地链
  transport: http('http://127.0.0.1:8545') // 本地RPC URL
});

// 数据库初始化
let db: any;

async function initDatabase() {
  db = await open({
    filename: './transfers.db',
    driver: sqlite3.Database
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
const transferEventAbi = parseAbiItem('event Transfer(address indexed from, address indexed to, uint256 value)');

// 索引转账记录
async function indexTransfers(tokenAddress: string, fromBlock: bigint, toBlock: bigint) {
  try {
    const logs = await client.getLogs({
      address: tokenAddress as `0x${string}`,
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
      
      await db.run(
        'INSERT OR IGNORE INTO transfers (tx_hash, block_number, from_address, to_address, value, timestamp, token_address) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [log.transactionHash, Number(log.blockNumber), from, to, value.toString(), Number(block.timestamp), tokenAddress]
      );
    }
    
    console.log(`Indexed ${logs.length} transfers from block ${fromBlock} to ${toBlock}`);
  } catch (error) {
    console.error('Error indexing transfers:', error);
  }
}

// API路由：获取地址的转账记录
app.get('/api/transfers/:address', async (req, res) => {
  try {
    const { address } = req.params;
    const { page = 1, limit = 20 } = req.query;
    
    const offset = (Number(page) - 1) * Number(limit);
    
    const transfers = await db.all(
      `SELECT * FROM transfers 
       WHERE from_address = ? OR to_address = ? 
       ORDER BY block_number DESC 
       LIMIT ? OFFSET ?`,
      [address, address, Number(limit), offset]
    );
    
    const total = await db.get(
      'SELECT COUNT(*) as count FROM transfers WHERE from_address = ? OR to_address = ?',
      [address, address]
    );
    
    res.json({
      transfers,
      pagination: {
        page: Number(page),
        limit: Number(limit),
        total: total.count
      }
    });
  } catch (error) {
    console.error('Error fetching transfers:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// 启动索引服务
async function startIndexing() {
  // 使用环境变量或默认的本地测试地址
  const TOKEN_ADDRESS = process.env.TOKEN_ADDRESS || '0x5FbDB2315678afecb367f032d93F642f64180aa3'; // Anvil默认部署地址
  let lastBlock = BigInt(0);
  
  try {
    // 获取最新的区块号
    const latestBlock = await client.getBlockNumber();
    console.log(`当前最新区块: ${latestBlock}`);
    
    // 从较早的区块开始索引（本地测试）
    lastBlock = latestBlock > BigInt(100) ? latestBlock - BigInt(100) : BigInt(0);
    
    // 定期索引新的转账
    setInterval(async () => {
      try {
        const currentBlock = await client.getBlockNumber();
        if (currentBlock > lastBlock) {
          console.log(`索引区块 ${lastBlock + BigInt(1)} 到 ${currentBlock}`);
          await indexTransfers(TOKEN_ADDRESS, lastBlock + BigInt(1), currentBlock);
          lastBlock = currentBlock;
        }
      } catch (error) {
        console.error('索引循环错误:', error);
      }
    }, 5000); // 每5秒检查一次（本地开发更频繁）
  } catch (error) {
    console.error('启动索引服务失败:', error);
  }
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