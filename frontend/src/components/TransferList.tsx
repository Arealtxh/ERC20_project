import React from 'react';

interface Transfer {
  id: number;
  from_address: string;
  to_address: string;
  value: string;
  transaction_hash: string;
  block_number: number;
  timestamp: string;
}

interface Pagination {
  page: number;
  limit: number;
  total: number;
  totalPages?: number;
}

interface TransferListProps {
  transfers: Transfer[];
  loading: boolean;
  pagination: Pagination;
  onPageChange: (page: number) => void;
}

const TransferList: React.FC<TransferListProps> = ({
  transfers,
  loading,
  pagination,
  onPageChange
}) => {
  const formatValue = (value: string) => {
    const num = parseFloat(value) / Math.pow(10, 18); // 假设18位小数
    return num.toFixed(4);
  };

  const formatAddress = (address: string) => {
    return `${address.slice(0, 6)}...${address.slice(-4)}`;
  };

  const formatDate = (timestamp: string) => {
    return new Date(timestamp).toLocaleString();
  };

  if (loading) {
    return <div className="loading">加载中...</div>;
  }

  if (transfers.length === 0) {
    return <div className="no-transfers">暂无传输记录</div>;
  }

  const totalPages = Math.ceil(pagination.total / pagination.limit);

  return (
    <div className="transfer-list">
      <div className="transfer-table">
        <div className="table-header">
          <div>发送方</div>
          <div>接收方</div>
          <div>数量</div>
          <div>交易哈希</div>
          <div>区块号</div>
          <div>时间</div>
        </div>
        {transfers.map((transfer) => (
          <div key={transfer.id} className="table-row">
            <div title={transfer.from_address}>
              {formatAddress(transfer.from_address)}
            </div>
            <div title={transfer.to_address}>
              {formatAddress(transfer.to_address)}
            </div>
            <div>{formatValue(transfer.value)}</div>
            <div title={transfer.transaction_hash}>
              <a 
                href={`https://etherscan.io/tx/${transfer.transaction_hash}`}
                target="_blank"
                rel="noopener noreferrer"
              >
                {formatAddress(transfer.transaction_hash)}
              </a>
            </div>
            <div>{transfer.block_number}</div>
            <div>{formatDate(transfer.timestamp)}</div>
          </div>
        ))}
      </div>
      
      {totalPages > 1 && (
        <div className="pagination">
          <button 
            onClick={() => onPageChange(pagination.page - 1)}
            disabled={pagination.page <= 1}
          >
            上一页
          </button>
          <span>
            第 {pagination.page} 页，共 {totalPages} 页
          </span>
          <button 
            onClick={() => onPageChange(pagination.page + 1)}
            disabled={pagination.page >= totalPages}
          >
            下一页
          </button>
        </div>
      )}
    </div>
  );
};

export default TransferList;