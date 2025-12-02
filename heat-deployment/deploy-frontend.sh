#!/bin/bash

LB_IP=$(openstack stack output show todo-3tier-stack loadbalancer_public_ip -f value -c output_value --insecure)

# Update and deploy
sed "s|http://localhost:8000|http://$LB_IP|g" frontend/index.html > /tmp/index.html
scp /tmp/index.html debian@$LB_IP:/tmp/
ssh debian@$LB_IP 'sudo cp /tmp/index.html /var/www/todo-app/'


openstack server remove floating ip todo-backend $TEMP_IP --insecure
openstack floating ip delete $TEMP_IP --insecure
