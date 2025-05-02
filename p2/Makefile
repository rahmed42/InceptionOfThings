run:
# Check if /dev/vboxdrv does not exist, install VirtualBox
	@if [ ! -e /dev/vboxdrv ]; then \
		echo "VirtualBox not installed, installing..."; \
		$(MAKE) install-virtualbox; \
	fi
	sudo vagrant up

clean: halt
	sudo vagrant destroy -f
	sudo rm -rf .vagrant 

halt:
	sudo vagrant halt ochichepS
	@echo "Vagrant machine halted"

re: clean run

# CONTROLLER
ssh-K3s-server:
	sudo vagrant ssh ochichepS

ifconfig-eth1-controller:
	sudo vagrant ssh ochichepS -c "ip a show eth1"

k3s-service-controller:
	sudo vagrant ssh ochichepS -c "sudo systemctl status k3s"

k3s-get-nodes-controller:
	sudo vagrant ssh ochichepS -c "sudo kubectl get nodes -o wide"

k3s-get-all-controller:
	sudo vagrant ssh ochichepS -c "sudo kubectl get all"

k3s-curl-app-controller:
	@echo ">>> curl app1"
	sudo vagrant ssh ochichepS -c "curl -H 'Host:app1.com' 192.168.56.110" 
	@echo ">>> curl app2"
	sudo vagrant ssh ochichepS -c "curl -H 'Host:app2.com' 192.168.56.110" 
	@echo ">>> curl app3"
	sudo vagrant ssh ochichepS -c "curl -H 'Host:app3.com' 192.168.56.110" 

# VAGRANT 
status:
	sudo vagrant status

# INSTALL VirtualBox
install-virtualbox:
	sudo apt update
	sudo apt install virtualbox-dkms linux-headers-$(uname -r)
	sudo dpkg-reconfigure virtualbox-dkms
	sudo dpkg-reconfigure virtualbox
	sudo modprobe vboxdrv
	