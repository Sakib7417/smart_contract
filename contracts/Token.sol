pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  // Additional state variables for ERC20
  mapping (address => mapping (address => uint256)) private allowances;
  
  // Token holder tracking
  address[] private tokenHolders;
  mapping (address => uint256) private holderIndex; // 1-based index
  
  // Dividend tracking
  mapping (address => uint256) private withdrawableDividend;
  uint256 private totalDividendsDistributed;

  // Helper function to add a holder to the list
  function addHolder(address account) private {
    if (holderIndex[account] == 0) {
      holderIndex[account] = tokenHolders.length + 1;
      tokenHolders.push(account);
    }
  }

  // Helper function to remove a holder from the list
  function removeHolder(address account) private {
    uint256 index = holderIndex[account];
    if (index > 0) {
      uint256 lastIndex = tokenHolders.length;
      if (index < lastIndex) {
        address lastHolder = tokenHolders[lastIndex - 1];
        tokenHolders[index - 1] = lastHolder;
        holderIndex[lastHolder] = index;
      }
      tokenHolders.pop();
      delete holderIndex[account];
    }
  }

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    require(balanceOf[msg.sender] >= value, "Insufficient balance");
    
    // Update sender
    balanceOf[msg.sender] = balanceOf[msg.sender].sub(value);
    if (balanceOf[msg.sender] == 0) {
      removeHolder(msg.sender);
    }
    
    // Update receiver
    if (value > 0) {
      bool wasZero = (balanceOf[to] == 0);
      balanceOf[to] = balanceOf[to].add(value);
      if (wasZero) {
        addHolder(to);
      }
    }
    
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    allowances[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(balanceOf[from] >= value, "Insufficient balance");
    require(allowances[from][msg.sender] >= value, "Insufficient allowance");
    
    // Update allowance
    allowances[from][msg.sender] = allowances[from][msg.sender].sub(value);
    
    // Update sender
    balanceOf[from] = balanceOf[from].sub(value);
    if (balanceOf[from] == 0) {
      removeHolder(from);
    }
    
    // Update receiver
    if (value > 0) {
      bool wasZero = (balanceOf[to] == 0);
      balanceOf[to] = balanceOf[to].add(value);
      if (wasZero) {
        addHolder(to);
      }
    }
    
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Must supply ETH");
    
    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);
    
    addHolder(msg.sender);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "No balance to burn");
    
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    
    removeHolder(msg.sender);
    
    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return tokenHolders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > tokenHolders.length) {
      return address(0);
    }
    return tokenHolders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Must supply ETH");
    require(totalSupply > 0, "No token holders");
    
    // Distribute dividend proportionally to current holders
    for (uint256 i = 0; i < tokenHolders.length; i++) {
      address holder = tokenHolders[i];
      uint256 dividend = msg.value.mul(balanceOf[holder]).div(totalSupply);
      withdrawableDividend[holder] = withdrawableDividend[holder].add(dividend);
    }
    
    totalDividendsDistributed = totalDividendsDistributed.add(msg.value);
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return withdrawableDividend[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = withdrawableDividend[msg.sender];
    require(amount > 0, "No dividend to withdraw");
    
    withdrawableDividend[msg.sender] = 0;
    dest.transfer(amount);
  }
}