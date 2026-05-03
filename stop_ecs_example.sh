#!/bin/bash
# run_stop.sh - 运行停止ECS实例的脚本（无需参数）

echo "正在执行ECS实例停止操作..."
python3 /mnt/stop_ecs_instance.py

# 检查执行结果
if [ $? -eq 0 ]; then
    echo "✅ 脚本执行成功"
else
    echo "❌ 脚本执行失败"
    exit 1
fi