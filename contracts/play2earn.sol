// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title Plan2earn
 * @dev A decentralized goal-setting and achievement platform where users earn tokens for completing their plans
 * @author Plan2earn Team
 */
contract Plan2earn {
    
    // Events
    event GoalCreated(uint256 indexed goalId, address indexed user, string description, uint256 stakeAmount, uint256 deadline);
    event GoalCompleted(uint256 indexed goalId, address indexed user, uint256 rewardAmount);
    event GoalFailed(uint256 indexed goalId, address indexed user, uint256 forfeitAmount);
    
    // Structs
    struct Goal {
        uint256 id;
        address user;
        string description;
        uint256 stakeAmount;
        uint256 deadline;
        bool isCompleted;
        bool isActive;
        uint256 createdAt;
    }
    
    // State variables
    mapping(uint256 => Goal) public goals;
    mapping(address => uint256[]) public userGoals;
    mapping(address => uint256) public userBalances;
    
    uint256 public nextGoalId = 1;
    uint256 public totalStakedAmount;
    uint256 public rewardMultiplier = 150; // 150% reward for completed goals
    
    address public owner;
    
    // Modifiers
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner can call this function");
        _;
    }
    
    modifier validGoal(uint256 _goalId) {
        require(_goalId > 0 && _goalId < nextGoalId, "Invalid goal ID");
        require(goals[_goalId].isActive, "Goal is not active");
        _;
    }
    
    constructor() {
        owner = msg.sender;
    }
    
    /**
     * @dev Core Function 1: Create a new goal with stake
     * @param _description Description of the goal
     * @param _durationInDays Duration in days to complete the goal
     */
    function createGoal(string memory _description, uint256 _durationInDays) external payable {
        require(msg.value > 0, "Stake amount must be greater than 0");
        require(_durationInDays > 0 && _durationInDays <= 365, "Duration must be between 1 and 365 days");
        require(bytes(_description).length > 0, "Goal description cannot be empty");
        
        uint256 deadline = block.timestamp + (_durationInDays * 1 days);
        
        goals[nextGoalId] = Goal({
            id: nextGoalId,
            user: msg.sender,
            description: _description,
            stakeAmount: msg.value,
            deadline: deadline,
            isCompleted: false,
            isActive: true,
            createdAt: block.timestamp
        });
        
        userGoals[msg.sender].push(nextGoalId);
        totalStakedAmount += msg.value;
        
        emit GoalCreated(nextGoalId, msg.sender, _description, msg.value, deadline);
        nextGoalId++;
    }
    
    /**
     * @dev Core Function 2: Mark goal as completed and claim reward
     * @param _goalId ID of the goal to complete
     */
    function completeGoal(uint256 _goalId) external validGoal(_goalId) {
        Goal storage goal = goals[_goalId];
        require(goal.user == msg.sender, "Only goal creator can mark as completed");
        require(block.timestamp <= goal.deadline, "Goal deadline has passed");
        require(!goal.isCompleted, "Goal already completed");
        
        goal.isCompleted = true;
        goal.isActive = false;
        
        // Calculate reward (stake amount + bonus)
        uint256 rewardAmount = (goal.stakeAmount * rewardMultiplier) / 100;
        
        // Ensure contract has enough balance for reward
        if (address(this).balance >= rewardAmount) {
            userBalances[msg.sender] += rewardAmount;
            totalStakedAmount -= goal.stakeAmount;
            
            emit GoalCompleted(_goalId, msg.sender, rewardAmount);
        } else {
            // Fallback: return original stake if not enough rewards
            userBalances[msg.sender] += goal.stakeAmount;
            totalStakedAmount -= goal.stakeAmount;
            
            emit GoalCompleted(_goalId, msg.sender, goal.stakeAmount);
        }
    }
    
    /**
     * @dev Core Function 3: Process failed goals and redistribute stakes
     * @param _goalId ID of the goal that failed
     */
    function processFailedGoal(uint256 _goalId) external validGoal(_goalId) {
        Goal storage goal = goals[_goalId];
        require(block.timestamp > goal.deadline, "Goal deadline has not passed yet");
        require(!goal.isCompleted, "Goal was completed");
        
        // Anyone can call this function to process failed goals
        goal.isActive = false;
        totalStakedAmount -= goal.stakeAmount;
        
        // Failed stake goes to reward pool (stays in contract)
        emit GoalFailed(_goalId, goal.user, goal.stakeAmount);
    }
    
    /**
     * @dev Withdraw earned rewards
     */
    function withdrawRewards() external {
        uint256 amount = userBalances[msg.sender];
        require(amount > 0, "No rewards to withdraw");
        
        userBalances[msg.sender] = 0;
        payable(msg.sender).transfer(amount);
    }
    
    /**
     * @dev Get user's goal IDs
     * @param _user Address of the user
     * @return Array of goal IDs
     */
    function getUserGoals(address _user) external view returns (uint256[] memory) {
        return userGoals[_user];
    }
    
    /**
     * @dev Get goal details
     * @param _goalId ID of the goal
     * @return Goal struct details
     */
    function getGoalDetails(uint256 _goalId) external view returns (Goal memory) {
        return goals[_goalId];
    }
    
    /**
     * @dev Emergency withdraw function for owner
     */
    function emergencyWithdraw() external onlyOwner {
        payable(owner).transfer(address(this).balance);
    }
    
    /**
     * @dev Get contract balance
     */
    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }
    
    // Allow contract to receive Ether
    receive() external payable {}
}
