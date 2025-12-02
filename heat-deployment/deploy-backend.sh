#!/bin/bash


STACK_NAME="${1:-todo-3tier-stack}"
LB_IP=$(openstack stack output show "$STACK_NAME" loadbalancer_public_ip -f value -c output_value --insecure 2>/dev/null)
BACKEND_IP=$(openstack stack output show "$STACK_NAME" backend_ip -f value -c output_value --insecure 2>/dev/null)

# Package and deploy
tar -czf /tmp/backend.tar.gz -C backend alembic.ini app main.py alembic 2>/dev/null || \
    tar -czf /tmp/backend.tar.gz -C backend app alembic
scp -oProxyJump=debian@$LB_IP /tmp/backend.tar.gz debian@"$BACKEND_IP":/tmp/
ssh -J debian@"$LB_IP" debian@"$BACKEND_IP" 'cd /opt/todo-app && sudo tar -xzf /tmp/backend.tar.gz && sudo systemctl restart todo-backend && /opt/todo-app/venv/bin/alembic upgrade head'

