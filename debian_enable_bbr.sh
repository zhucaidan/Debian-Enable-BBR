#!/bin/bash

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

echo -e "${GREEN}>>> 正在检测并开启 TCP BBR...${NC}"

# 1. 检查是否已经是 root 用户
if [[ $EUID -ne 0 ]]; then
   echo -e "${RED}错误: 必须以 root 权限运行此脚本！${NC}"
   exit 1
fi

# 2. 清理旧配置，防止冗余或冲突 (增加文件判断，避免报错)
if [ -f /etc/sysctl.conf ]; then
    sed -i '/net.core.default_qdisc/d' /etc/sysctl.conf
    sed -i '/net.ipv4.tcp_congestion_control/d' /etc/sysctl.conf
fi

# 3. 创建独立配置文件 (高优先级)
cat > /etc/sysctl.d/99-z-bbr.conf << 'INNER'
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
INNER

# 4. 强制内核启动时加载 tcp_bbr 模块 (解决 Debian 13 重启失效的关键)
if [ ! -f /etc/modules-load.d/bbr.conf ]; then
    echo "tcp_bbr" > /etc/modules-load.d/bbr.conf
    echo -e "${GREEN}已添加内核模块自动加载配置。${NC}"
fi

# 5. 立即生效配置
# 提前手动加载模块，确保下面的 sysctl 能顺利挂载 bbr 并且通过最终检测
modprobe tcp_bbr 2>/dev/null || true
sysctl -p /etc/sysctl.d/99-z-bbr.conf

# 6. 验证结果
echo "---------------------------------------"
if lsmod | grep -q bbr; then
    echo -e "${GREEN}检测结果: BBR 模块已成功加载！${NC}"
else
    echo -e "${RED}检测结果: BBR 模块未发现，请尝试重启系统。${NC}"
fi

if sysctl net.ipv4.tcp_congestion_control | grep -q bbr; then
    echo -e "${GREEN}内核参数: BBR 已激活！${NC}"
else
    echo -e "${RED}内核参数: 激活失败，请检查内核版本是否高于 4.9。${NC}"
fi
echo "---------------------------------------"
echo -e "${GREEN}配置完成！为了确保万无一失，建议执行 reboot 重启系统。${NC}"
