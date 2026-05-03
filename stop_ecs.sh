#!/bin/bash
# run_experiments_and_stop.sh - 先执行实验脚本，再执行ECS停止脚本

# 设置脚本执行模式：遇到错误立即退出，方便定位问题
set -e

# 第一步：执行实验脚本
echo "========================================"
echo "开始执行实验脚本: /mnt/experiment/run_all_experiments.sh"
echo "========================================"
/mnt/experiment/run_all_experiments.sh

# 检查实验脚本执行结果
if [ $? -ne 0 ]; then
    echo "❌ 实验脚本执行失败，终止后续操作"
    exit 1
fi

# 第二步：执行ECS停止操作
echo -e "\n========================================"
echo "开始执行ECS实例停止操作..."
echo "========================================"
python3 /mnt/stop_ecs_instance.py

# 检查ECS停止脚本执行结果
if [ $? -eq 0 ]; then
    echo "✅ ECS实例停止操作执行成功"
else
    echo "❌ ECS实例停止操作执行失败"
    exit 1
fi

echo -e "\n🎉 所有操作执行完成！"
exit 0