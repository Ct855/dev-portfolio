using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;

    public enum SwordType
    {
        Regular,
        Bounce,
        Pierce,
        Spin
    }
public class ThrowSwordSkill : Skill
{
    public SwordType swordType = SwordType.Regular;
    [Header("弹跳信息")]
    [SerializeField] private int amountofBounce = 4;
    [SerializeField] private float bounceGravity;
    [Header("穿刺信息")]
    [SerializeField] private int amountOfPierce;
    [SerializeField] private float pierceGravity;
    [Header("旋转信息")]
    [SerializeField] private float MaxTravelDistance = 7;
    [SerializeField] private float SpinDuration = 2;
    [SerializeField] private float SpinGravity = 1;
    [SerializeField] private float hitCooldown = .35f;
    [Header("技能信息")]
    [SerializeField] private GameObject swordPrefab;
    [SerializeField] private Vector2 launchForce;
    [SerializeField] private float swordGravity;
    private Vector2 finaldir;
    [Header("瞄准次数")]
    [SerializeField] private int numberofDots;
    [SerializeField] private float spaceBetween;
    [SerializeField] private GameObject dotPrefab;
    [SerializeField] private Transform dotsParent;
    private GameObject[] dots;
    private Transform sword;

    public void Enter()
    {
        
        sword = Player.Sword.transform;
        if (Player.transform.position.x > sword.position.x && Player.facingdir == 1)
        {
            Player.Flip();
        }
        else if (Player.transform.position.x < sword.position.x && Player.facingdir == -1)
        {
            Player.Flip();
        }
        if (!Player.Sword) return;
    }
    protected override void Start()
    {
        base.Start();
        GenerateDots();
        
    }

    private void SetUpGravity()
    {
        switch(swordType){
            case SwordType.Regular:
                {
                    swordType = SwordType.Regular;
                    swordGravity = 4;
                    break;
                }
            case SwordType.Bounce:
            {
                swordType = SwordType.Bounce;
                    swordGravity = bounceGravity;
                    break;
            }
            case SwordType.Pierce:
                {
                    swordType= SwordType.Pierce;
                    swordGravity = pierceGravity;
                    break; 
                }
            case SwordType.Spin:
                {
                    swordType= SwordType.Spin;
                    swordGravity = SpinGravity;
                    break;
                }

        }
        /*
        if(swordType == SwordType.Bounce)
        {
            swordGravity = bounceGravity;
        }
        else if(swordType == SwordType.Pierce)
        {
            swordGravity = pierceGravity;
        } */
    }

    protected override void Update()
    {
        if (Input.GetKey(KeyCode.Q))
        {
            finaldir = new Vector2(AimDirection().normalized.x * launchForce.x,AimDirection().normalized.y * launchForce.y);
            DotsActive(true); //生成抛物线
            for ( int i = 0;i < dots.Length; i++)
            {
                dots[i].transform.position = DotsPosition(i *  spaceBetween);
            }
            Vector2 mousePosition = Camera.main.ScreenToWorldPoint(Input.mousePosition);
            if (Player.transform.position.x > mousePosition.x && Player.facingdir == 1)
            {
                Player.Flip();
            }
            else if (Player.transform.position.x < mousePosition.x && Player.facingdir == -1)
            {
                Player.Flip();
            }

        }
        if (Input.GetKeyUp(KeyCode.Q))
        {
            DotsActive(false);//取消抛物线
        }
        SetUpGravity();
    }
    public void createSword()
    {
        GameObject newsword = Instantiate(swordPrefab,Player.AttackCheck.position,transform.rotation);
        SwordSkillController newSwordScript = newsword.GetComponent<SwordSkillController>();
        switch (swordType)
        {
            case SwordType.Bounce:
                newSwordScript.SetUpBounce(true, amountofBounce);
                break;
            case SwordType.Pierce:
                newSwordScript.SetUpPierce(amountOfPierce);

                break;
            case SwordType.Spin:
                newSwordScript.SetUpSpin(true, MaxTravelDistance, SpinDuration,hitCooldown);
                break;
        }
        newSwordScript.SetUpSword(finaldir, swordGravity, Player);
        Player.AssignNewSword(newsword);
        DotsActive(false);
    }
    #region Aimregion
    public Vector2 AimDirection()
    {
        Vector2 playerPosition = Player.transform.position;
        Vector2 MousePosition = Camera.main.ScreenToWorldPoint(Input.mousePosition);
        Vector2 direction = MousePosition - playerPosition;
        return direction;
    }
    public void DotsActive(bool isActive)
    {
        for(int i = 0;i < dots.Length;i++)
        {
            dots[i].SetActive(isActive);
        }
    }
    private void GenerateDots()
    {
        dots = new GameObject[numberofDots];
        for(int i = 0; i < numberofDots;i++)
        {
            dots[i] = Instantiate(dotPrefab,Player.transform.position,Quaternion.identity,dotsParent);
            dots[i].SetActive(false);
        }
    }
    private Vector2 DotsPosition(float t) {
    Vector2 position = (Vector2)Player.transform.position + new Vector2 (
              AimDirection().normalized.x * launchForce.x
            , AimDirection().normalized.y * launchForce.y)
            * t + .5f * (Physics2D.gravity * swordGravity) * (t * t);
        return position;
    }
    #endregion
}
