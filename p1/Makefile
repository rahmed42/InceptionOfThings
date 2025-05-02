run:
# Check if /dev/vboxdrv does not exist, install VirtualBox
	@if [ ! -e /dev/vboxdrv ]; then \
		echo "VirtualBox not installed, installing..."; \
		$(MAKE) install-virtualbox; \
	fi
	sudo vagrant up

clean: halt
	sudo vagrant destroy -f
	sudo rm -rf .vagrant node-token

halt:
	sudo vagrant halt ochichepS ochichepSW
	@echo "Vagrant machines halted"

re: clean run

# CONTROLLER
ssh-controller:
	sudo vagrant ssh ochichepS

ifconfig-eth1-controller:
	sudo vagrant ssh ochichepS -c "ip a show eth1"

k3s-service-controller:
	sudo vagrant ssh ochichepS -c "sudo systemctl status k3s"

k3s-get-nodes-controller:
	sudo vagrant ssh ochichepS -c "sudo kubectl get nodes -o wide"

# WORKER
ifconfig-eth1-worker:
	sudo vagrant ssh ochichepSW -c "ip a show eth1"

ssh-worker:
	sudo vagrant ssh ochichepSW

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
