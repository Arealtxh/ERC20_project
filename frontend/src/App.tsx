import React, { useState, useEffect } from 'react';
import { ConnectButton } from '@rainbow-me/rainbowkit';
import { useAccount } from 'wagmi';
import TransferList from './components/TransferList';
import './App.css';

function App() {
  const { address, isConnected } = useAccount();
  const [transfers, setTransfers] = useState([]);
  const [loading, setLoading] = useState(false);
  const [pagination, setPagination] = useState({ page: 1, limit: 20, total: 0 });

  const fetchTransfers = async (page = 1) => {
    if (!address) return;
    
    setLoading(true);
    try {
      const response = await fetch(
        `http://localhost:3001/api/transfers/${address}?page=${page}&limit=${pagination.limit}`
      );
      const data = await response.json();
      setTransfers(data.transfers);
      setPagination(data.pagination);
    } catch (error) {
      console.error('Error fetching transfers:', error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (isConnected && address) {
      fetchTransfers();
    }
  }, [isConnected, address]);

  return (
    <div className="App">
      <header className="App-header">
        <h1>ERC20 Transfer Tracker</h1>
        <ConnectButton />
      </header>
      
      <main className="App-main">
        {isConnected ? (
          <div>
            <h2>Transfer History for {address}</h2>
            <TransferList 
              transfers={transfers}
              loading={loading}
              pagination={pagination}
              onPageChange={fetchTransfers}
            />
          </div>
        ) : (
          <div className="connect-prompt">
            <p>Please connect your wallet to view transfer history</p>
          </div>
        )}
      </main>
    </div>
  );
}

export default App;