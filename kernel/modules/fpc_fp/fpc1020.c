// SPDX-License-Identifier: GPL-2.0
/*
 * FPC1020 fingerprint sensor platform driver - Moto G20 (java / p352)
 *
 * Reconstructed from the GPL v2 stock module fpc_fp.ko (RTAS31.68-66-3,
 * original author: sheldon <sheldon.xie@fingerprints.com>).
 */
#include <linux/delay.h>
#include <linux/device.h>
#include <linux/gpio.h>
#include <linux/interrupt.h>
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/of_gpio.h>
#include <linux/pinctrl/consumer.h>
#include <linux/platform_device.h>
#include <linux/pm_wakeup.h>
#include <linux/spi/spi.h>

#define FPC_DTS_NAME	"fpc,fpc1020"
#define FPC_DTS_NODE	"chipone,fingerprint"	/* node shared with chipone_fp */
#define FPC_TTW_HOLD_TIME 1000

enum { FPC_VDD, FPC_RST, FPC_INT, FPC_GPIO_MAX };
enum { FPC_POWER_ON = 9, FPC_POWER_OFF = 10 };

struct fpc_dev {
	s32 clk_enable;
	s32 wakeup_enable;
	s32 irq_num;
	s32 gpio[FPC_GPIO_MAX];
	struct device *dev;
	struct spi_device *spidev;
	struct wakeup_source *ttw_wl;
	struct platform_device *pldev;
};

struct fpc_pdts {
	char name[12];
	u8 delay;
};

static struct fpc_dev m_dev;

static const char m_gpio_name[FPC_GPIO_MAX][16] = {
	"fpc,vdd", "fpreset-gpios", "fpint-gpios",
};

/*
 * Same bytes as stock. 12-character names have no NUL of their own: the
 * delay byte ends them, so the first "fpc_rst_high" (delay 2) can never match
 * a pinctrl state. Harmless: stock logs "not found" and goes on.
 */
static const struct fpc_pdts m_pdts[] = {
	{ "fpc_vdd_on",   2 },
	{ "fpc_rst_high", 2 },
	{ "fpc_rst_low",  3 },
	{ "fpc_rst_high", 0 },
	{ "fpc_spi_cs",   0 },
	{ "fpc_spi_clk",  0 },
	{ "fpc_spi_miso", 0 },
	{ "fpc_spi_mosi", 0 },
};

static irqreturn_t fpc_irq_handler(int irq, void *handle);

static void fpc_gpio_power(int state)
{
	int i;

	if (m_dev.gpio[FPC_VDD] >= 0) {
		gpio_direction_output(m_dev.gpio[FPC_VDD], state == FPC_POWER_ON);
		msleep(2);
	}
	if (state == FPC_POWER_OFF) {
		for (i = 0; i < FPC_GPIO_MAX; i++)
			if (m_dev.gpio[i] >= 0)
				devm_gpio_free(m_dev.dev, m_dev.gpio[i]);
		disable_irq_wake(m_dev.irq_num);
		devm_free_irq(m_dev.dev, m_dev.irq_num, &m_dev);
	}
	printk(KERN_INFO "%s, %s\n", __func__, state == FPC_POWER_ON ? "on" : "off");
}

static void fpc_gpio_reset(void)
{
	gpio_direction_output(m_dev.gpio[FPC_RST], 1);
	msleep(2);
	gpio_set_value(m_dev.gpio[FPC_RST], 0);
	msleep(3);
	gpio_set_value(m_dev.gpio[FPC_RST], 1);
	printk(KERN_INFO "%s\n", __func__);
}

static int fpc_request_gpio(void)
{
	int i, status;
	struct device_node *node;

	node = of_find_compatible_node(NULL, NULL, FPC_DTS_NODE);
	if (!node) {
		printk(KERN_ERR "%s, err is %s in dts ?\n", __func__, FPC_DTS_NAME);
		return -1;
	}
	for (i = 0; i < FPC_GPIO_MAX; i++) {
		m_dev.gpio[i] = of_get_named_gpio(node, m_gpio_name[i], 0);
		if (m_dev.gpio[i] < 0) {
			printk(KERN_INFO "%s, not found %s in dts\n", __func__, m_gpio_name[i]);
			continue;
		}
		status = devm_gpio_request(m_dev.dev, m_dev.gpio[i], m_gpio_name[i]);
		if (status) {
			printk(KERN_ERR "%s, err devm_gpio_request status = %d, gpio = %d\n",
			       __func__, status, m_dev.gpio[i]);
			return -1;
		}
	}
	printk(KERN_INFO "%s\n", __func__);
	return 0;
}

static void fpc_pinctrl_gpio(void)
{
	int i;
	struct pinctrl *ptl;
	struct pinctrl_state *ptl_s;

	ptl = devm_pinctrl_get(m_dev.dev);
	if (IS_ERR(ptl)) {
		printk(KERN_INFO "%s, no pinctrl dts, run gpio func\n", __func__);
		fpc_gpio_power(FPC_POWER_ON);
		fpc_gpio_reset();
		return;
	}
	for (i = 0; i < ARRAY_SIZE(m_pdts); i++) {
		ptl_s = pinctrl_lookup_state(ptl, m_pdts[i].name);
		if (IS_ERR(ptl_s)) {
			printk(KERN_INFO "%s, not found %s\n", __func__, m_pdts[i].name);
			continue;
		}
		pinctrl_select_state(ptl, ptl_s);
		if (m_pdts[i].delay)
			msleep(m_pdts[i].delay);
	}
}

static void fpc_read_id(void)
{
	printk(KERN_INFO "%s, do nothing\n", __func__);
}

static void fpc_request_irq(void)
{
	int status;
	int irq_gpio = m_dev.gpio[FPC_INT];
	int irqf = IRQF_TRIGGER_RISING | IRQF_ONESHOT | IRQF_NO_SUSPEND;

	gpio_direction_input(irq_gpio);
	m_dev.irq_num = gpio_to_irq(irq_gpio);
	if (!m_dev.irq_num) {
		printk(KERN_ERR "%s, err gpio_to_irq\n", __func__);
		return;
	}
	status = devm_request_threaded_irq(m_dev.dev, m_dev.irq_num, NULL,
					   fpc_irq_handler, irqf,
					   dev_name(m_dev.dev), &m_dev);
	if (status) {
		printk(KERN_ERR "%s, err request m_dev.irq_num = %d, status = %d\n",
		       __func__, m_dev.irq_num, status);
		return;
	}
	enable_irq_wake(m_dev.irq_num);
	printk(KERN_INFO "%s, irq_gpio = %d, irq_num = %d", __func__, irq_gpio, m_dev.irq_num);
}

static ssize_t wakeup_enable_set(struct device *dev, struct device_attribute *attr,
				 const char *buf, size_t count)
{
	m_dev.wakeup_enable = !strncmp(buf, "enable", strlen("enable"));
	return count;
}
static DEVICE_ATTR(wakeup_enable, S_IWUSR, NULL, wakeup_enable_set);

static ssize_t irq_get(struct device *dev, struct device_attribute *attr, char *buf)
{
	int irq1 = gpio_get_value(m_dev.gpio[FPC_INT]);

	return scnprintf(buf, PAGE_SIZE, "%i\n", irq1);
}

static ssize_t irq_ack(struct device *dev, struct device_attribute *attr,
		       const char *buf, size_t count)
{
	return count;
}
static DEVICE_ATTR(irq, S_IRUSR | S_IWUSR, irq_get, irq_ack);

static ssize_t clk_enable_set(struct device *dev, struct device_attribute *attr,
			      const char *buf, size_t count)
{
	return count;
}
static DEVICE_ATTR(clk_enable, S_IWUSR, NULL, clk_enable_set);

/* The HAL writes "enable"/"disable" once it knows which sensor is fitted. */
static ssize_t compatible_all_set(struct device *dev, struct device_attribute *attr,
				  const char *buf, size_t count)
{
	if (!strncmp(buf, "enable", strlen("enable"))) {
		if (!fpc_request_gpio()) {
			fpc_pinctrl_gpio();
			fpc_read_id();
		}
		fpc_request_irq();
	} else if (!strncmp(buf, "disable", strlen("disable"))) {
		fpc_gpio_power(FPC_POWER_OFF);
	}
	return count;
}
static DEVICE_ATTR(compatible_all, S_IWUSR, NULL, compatible_all_set);

static struct attribute *fpc_attributes[] = {
	&dev_attr_wakeup_enable.attr,
	&dev_attr_irq.attr,
	&dev_attr_clk_enable.attr,
	&dev_attr_compatible_all.attr,
	NULL
};

static const struct attribute_group fpc_attribute_group = {
	.attrs = fpc_attributes,
};

static irqreturn_t fpc_irq_handler(int irq, void *handle)
{
	if (m_dev.wakeup_enable == 1)
		__pm_wakeup_event(m_dev.ttw_wl, FPC_TTW_HOLD_TIME);
	sysfs_notify(&m_dev.dev->kobj, NULL, dev_attr_irq.attr.name);
	return IRQ_HANDLED;
}

static int fpc_sys_init(void)
{
	int status = sysfs_create_group(&m_dev.dev->kobj, &fpc_attribute_group);

	if (status) {
		printk(KERN_ERR "%s err line:%d status = %d", __func__, __LINE__, status);
		return -1;
	}
	m_dev.ttw_wl = wakeup_source_register(m_dev.dev, "fpc_ttw_wl");
	printk(KERN_INFO "%s, compatible\n", __func__);
	return 0;
}

static int fpc_probe(struct platform_device *dev)
{
	m_dev.pldev = dev;
	m_dev.dev = &dev->dev;
	return fpc_sys_init();
}

static int fpc_remove(struct platform_device *dev)
{
	sysfs_remove_group(&dev->dev.kobj, &fpc_attribute_group);
	fpc_gpio_power(FPC_POWER_OFF);
	wakeup_source_unregister(m_dev.ttw_wl);
	return 0;
}

static struct of_device_id fpc_of_match[] = {
	{ .compatible = FPC_DTS_NAME, },
	{}
};
MODULE_DEVICE_TABLE(of, fpc_of_match);

static struct platform_driver fpc_platform_driver = {
	.driver = {
		.name = "fpc1020",
		.owner = THIS_MODULE,
		.of_match_table = fpc_of_match,
	},
	.probe = fpc_probe,
	.remove = fpc_remove,
};

static int __init fpc_init(void)
{
	int status = platform_driver_register(&fpc_platform_driver);

	if (status)
		printk(KERN_ERR "%s, err status = %d.\n", __func__, status);
	else
		printk(KERN_INFO "%s, ok.\n", __func__);
	return status;
}

static void __exit fpc_exit(void)
{
	platform_driver_unregister(&fpc_platform_driver);
}

module_init(fpc_init);
module_exit(fpc_exit);
MODULE_LICENSE("GPL v2");
MODULE_AUTHOR("sheldon <sheldon.xie@fingerprints.com>");
